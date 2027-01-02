"""window.py <folder> [--no-store]: starts the executable `program/bin/window` of the folder on a virtual screen, and sends ten keys and clicks.

The folder gets the picture `first.png`, one picture for each step, and `window.log`. The exit code is 0 in this case:
  - the first picture is no empty window
  - the saved file has the typed text
  - a command of 2 seconds ends while the pointer moves, and the window takes a click after it
  - the program reads a guide of its folder `share`
  - the editor kept no fault, and it still runs at the end
A command and a read of the faults run new code in the program, which needs the store that built it. With `--no-store`, as on another computer,
these two checks do not run.
"""
import ctypes, json, os, shutil, socket, struct, subprocess, sys, tempfile, threading, time, zlib

folder = os.path.abspath(sys.argv[1])
has_store = '--no-store' not in sys.argv[2:]
display, port = ':%d' % (60 + os.getpid() % 900), 9876
work = tempfile.mkdtemp(prefix='window-')
os.mkdir(work + '/screen'); os.mkdir(work + '/files')
document = work + '/files/one.json'
open(document, 'w').write('{"a": [1, 2, 3]}\n')
wrong = []


def check(name, is_right, found=''):
    print(('right ' if is_right else 'WRONG ') + name, found, flush=True)
    if not is_right:
        wrong.append(name)


# ── the program and its screen ──

screen = subprocess.Popen(['Xvfb', display, '-screen', '0', '1500x940x24', '-nolisten', 'tcp', '-fbdir', work + '/screen'], stderr=subprocess.DEVNULL)
time.sleep(1)
environment = {name: value for name, value in os.environ.items() if name not in ('WAYLAND_DISPLAY', 'DBUS_SESSION_BUS_ADDRESS', 'SDL_VIDEODRIVER') and not name.startswith(('JULIA', 'GIULIA'))}
environment.update(DISPLAY=display, HOME=work, TMPDIR=work, SDL_AUDIODRIVER='dummy', LD_LIBRARY_PATH=open(folder + '/library-path.txt').read().strip(),
                   **{'XDG_%s_HOME' % name: work + '/' + name.lower() for name in ('CONFIG', 'CACHE', 'DATA', 'STATE')})
log = open(folder + '/window.log', 'w')
start = time.time()
program = subprocess.Popen([folder + '/program/bin/window', '--root=' + work + '/files', '--mcp=%d' % port, '--assistant=none', document], env=environment, cwd=work + '/files',
                           stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT)


def end(text=None):
    if text is not None:
        check('the program runs', False, text)
    program.terminate()
    try:
        print('the exit code after the signal TERM is', program.wait(15))
    except subprocess.TimeoutExpired:
        program.kill(); print('the program does not end after the signal TERM')
    screen.kill(); log.close()
    print('the last lines of the program:\n' + open(folder + '/window.log').read()[-3000:])
    shutil.rmtree(work, ignore_errors=True)
    print('THE WINDOW IS GOOD' if not wrong else 'THE WINDOW IS NOT GOOD: ' + '; '.join(wrong), flush=True)
    sys.exit(1 if wrong else 0)


while True:
    try:
        socket.create_connection(('127.0.0.1', port), 1).close(); break
    except OSError:
        if program.poll() is not None or time.time() - start > 180:
            end('the server does not answer, exit code %s' % program.poll())
        time.sleep(0.05)
print('the server takes a connection after %.2f s' % (time.time() - start), flush=True)


# ── the picture ──

def read_pixels(wait=3.0):
    "The size and the pixels of the screen, when two reads with a pause between them are equal, or after `wait` seconds, because a caret blinks. A pixel has the bytes blue, green, red and one more."
    before, begin = None, time.time()
    while True:
        data = open(work + '/screen/Xvfb_screen0', 'rb').read()
        header = struct.unpack('>25I', data[:100])
        pixels = (header[4], header[5], data[header[0] + 12 * header[19]:])
        if pixels == before or time.time() - begin > wait:
            return pixels
        before = pixels; time.sleep(0.5)


def save_picture(picture, name):
    width, height, pixels = picture
    colors = bytearray(3 * width * height)
    colors[0::3], colors[1::3], colors[2::3] = pixels[2::4], pixels[1::4], pixels[0::4]
    rows = b''.join(b'\0' + bytes(colors[3 * width * row:3 * width * (row + 1)]) for row in range(height))
    part = lambda kind, data: struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    with open(folder + '/' + name + '.png', 'wb') as file:
        file.write(b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)) + part(b'IDAT', zlib.compress(rows, 6)) + part(b'IEND', b''))


def count_colors(picture):
    return len({picture[2][place:place + 3] for place in range(0, len(picture[2]) - 3, 4)})


# ── a client of the tool server ──

session, identifier = [], 0


def send(message):
    global session
    body = json.dumps(message).encode()
    lines = ['POST /mcp HTTP/1.1', 'Host: 127.0.0.1:%d' % port, 'Connection: close', 'Content-Type: application/json', 'Accept: application/json, text/event-stream',
             'MCP-Protocol-Version: 2025-06-18', *session, 'Content-Length: %d' % len(body)]
    answer = b''
    try:
        with socket.create_connection(('127.0.0.1', port), 300) as connection:
            connection.sendall(('\r\n'.join(lines) + '\r\n\r\n').encode() + body)
            while part := connection.recv(1 << 20):
                answer += part
    except OSError as fault:
        end('the connection ends: %s, exit code %s' % (fault, program.poll()))
    head, _, rest = answer.partition(b'\r\n\r\n')
    head = head.decode().split('\r\n')
    if any(line.lower() == 'transfer-encoding: chunked' for line in head):
        joined = b''
        while rest:
            size, _, rest = rest.partition(b'\r\n')
            if int(size, 16) == 0: break
            joined += rest[:int(size, 16)]; rest = rest[int(size, 16) + 2:]
        rest = joined
    session = session or [line for line in head if line.lower().startswith('mcp-session-id:')]
    return rest.decode()


def ask(method, parameters):
    global identifier
    identifier += 1
    body = send({'jsonrpc': '2.0', 'id': identifier, 'method': method, 'params': parameters})
    return json.loads(body) if body else None


def run_code(code):
    answer = ask('tools/call', {'name': 'execute_julia_code', 'arguments': {'code': code}})
    return '\n'.join(part.get('text', '') for part in answer['result']['content']) if answer and 'result' in answer else str(answer)


def read_faults():
    faults = run_code('join([string(record.site, " | ", record.message) for record in values(editor.faults.records)], "; ")').strip()
    return '' if faults in ('""', '\\"\\"') else faults


def check_faults(time_name):
    if not has_store:
        print('NOT CHECKED: the faults that the editor kept ' + time_name, flush=True)
        return
    faults = read_faults()
    check('the editor kept no fault ' + time_name, faults == '', faults[:1500])


# ── the keys and the clicks ──

x11, test = ctypes.CDLL('libX11.so.6'), ctypes.CDLL('libXtst.so.6')
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XStringToKeysym.restype = ctypes.c_ulong
x11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
test.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
test.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_ulong]
test.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
connection = x11.XOpenDisplay(display.encode())


def press(names):
    "One key, such as `End`, or a key with others that stay down, such as `Control_L s`."
    codes = [x11.XKeysymToKeycode(connection, x11.XStringToKeysym(name.encode())) for name in names.split()]
    for code in codes:
        test.XTestFakeKeyEvent(connection, code, 1, 0)
    for code in reversed(codes):
        test.XTestFakeKeyEvent(connection, code, 0, 0)
    x11.XSync(connection, 0)


def click(across, down):
    test.XTestFakeMotionEvent(connection, -1, across, down, 0); x11.XSync(connection, 0); time.sleep(0.1)
    test.XTestFakeButtonEvent(connection, 1, 1, 0); x11.XSync(connection, 0); time.sleep(0.05)
    test.XTestFakeButtonEvent(connection, 1, 0, 0); x11.XSync(connection, 0)


def check_long_command():
    "A command computes for 2 seconds in the program while the pointer moves over the window. After it, a click on the tab of the file changes the picture."
    before, answers = read_pixels(), []
    command = threading.Thread(target=lambda: answers.append(run_code('begin limit = time() + 2.0; while time() < limit end; "the command ended" end')))
    begin, moves = time.time(), 0
    command.start()
    while command.is_alive():
        test.XTestFakeMotionEvent(connection, -1, 200 + moves * 7 % 900, 200 + moves * 5 % 500, 0); x11.XSync(connection, 0)
        moves += 1; time.sleep(0.01)
    seconds = time.time() - begin
    check('a long command ends while the pointer moves', 'the command ended' in answers[0] and seconds >= 2 and moves > 50, '%.2f s, %d moves, %r' % (seconds, moves, answers[0][:200]))
    click(208, 151); time.sleep(0.3)
    after = read_pixels(); save_picture(after, 'after-long-command')
    check('the window takes a click after the long command', after != before)


# ── the run ──

ask('initialize', {'protocolVersion': '2025-06-18', 'capabilities': {}, 'clientInfo': {'name': 'complete-check', 'version': '1'}})
print('the first answer comes %.2f s after the start' % (time.time() - start), flush=True)
send({'jsonrpc': '2.0', 'method': 'notifications/initialized'})
picture = read_pixels(); save_picture(picture, 'first')
colors = count_colors(picture)
check('the first picture is no empty window', colors > 50, '%d colors' % colors)
check_faults('at the start')

# The tab of the file, the place behind the number 2, an undo of the 7, and the tab of the Explorer. The places fit the first window on this screen.
STEPS = [('click', '208 151'), ('click', '148 243'), ('key', '5'), ('key', 'Down'), ('key', '7'), ('key', 'Control_L z'), ('key', 'Left'), ('key', '4'), ('key', 'Control_L s'), ('click', '138 151')]
for number, (kind, value) in enumerate(STEPS, 1):
    click(*map(int, value.split())) if kind == 'click' else press(value)
    time.sleep(0.3); save_picture(read_pixels(), 'step-%02d' % number)
    print('step %d: %s %s' % (number, kind, value), flush=True)
    if program.poll() is not None:
        end('the program ended with %s in step %d' % (program.poll(), number))
if has_store:
    check_long_command()
guide = open(folder + '/program/share/projectured/documentation/design/concepts.md').read()
answer = ask('tools/call', {'name': 'read_resource', 'arguments': {'uri': 'resource://guide/design/concepts'}})
found = ''.join(part.get('text', '') for part in answer['result']['content']) if answer and 'result' in answer else str(answer)
check('the program reads a guide', guide.strip() in found, repr(found[:200]))
saved = open(document).read()
check('the saved file has the typed text', ''.join(saved.split()) == '{"a":[1,25,43]}', repr(saved))
check_faults('after the steps')
print(' '.join(' '.join(line.split()) for line in open('/proc/%d/status' % program.pid) if line.startswith(('VmHWM', 'VmRSS'))))
end()
