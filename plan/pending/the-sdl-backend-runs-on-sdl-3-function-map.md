# The SDL backend runs on SDL 3: each function and its SDL 3 form

The function map of [the-sdl-backend-runs-on-sdl-3.md](the-sdl-backend-runs-on-sdl-3.md), made on 2026-12-02 from the headers of SDL 3.4.0, SDL_ttf 3.2.2 and SDL_image 3.2.4 and from the sources of SDL 3.4.0, all of the release tags of github.com/libsdl-org.

Code: `projectured-julia/source/backend/sdl/` — `SdlBackend.jl` (B), `SdlHeldFrames.jl` (HF), `SdlWorkload.jl` (WL).
`SdlModule.jl` and `SystemColorQuery.jl` make no SDL call (the latter is Win32 only).

## 0. Baselines and evidence tags

- SDL2 side: SimpleDirectMediaLayer.jl 0.5.0 (`LibSDL2`), SDL2_jll 2.32.10, SDL2_ttf_jll 2.24.0, SDL2_image_jll 2.6.2 (environment/all/Manifest.toml).
- SDL3 side: headers from release-3.4.0, SDL_ttf.h 3.2.2, SDL_image.h 3.2.4.
- SDL3 runtime on this machine, measured:
  - `/usr/lib64/libSDL3.so.0`: `SDL_GetVersion()` answers 3004020, which is SDL 3.4.20.
  - `libSDL3_ttf.so.0`: `TTF_Version()` answers 3002002, which is 3.2.2.
  - `libSDL3_image.so.0`: `IMG_Version()` answers 3004008, which is 3.4.8. That is newer than the 3.2.4 header used here; the two IMG calls the code uses are the same in it.
- `/usr/lib64/libSDL2-2.0.so.0` is **sdl2-compat 2.32.74**, which runs on SDL3. It already shows the SDL3 behaviour of §2 H1. The probe below used the real SDL2 from the JLL artifact.
- Evidence tags:
  - `[H file:line]`: an SDL3 header (contract).
  - `[M n]`: line *n* of SDL's `README-migration.md`.
  - `[TM]`: `ttf-README-migration.md`.
  - `[HD n]`: line *n* of `docs/README-highdpi.md` (release-3.4.0).
  - `[S file:line]`: release-3.4.0 `.c` source. This is the implementation, not the contract.
  - `[P]`: a probe in Julia that calls SDL directly, run on the machine of the owner against SDL3 3.4.20 and the JLL's SDL2 2.32.10. The SDL2 run needs the JLL's `libiconv` on `LD_LIBRARY_PATH`.
  - `[T]`: needs a runtime test. Unverified.
- Every SDL3 signature below was copied from a header.
  - Headers: `include/SDL3/` of the tag `release-3.4.0`.
  - Sources: the tag `release-3.4.0` (`SDL3_*.c`, with `v_*`/`w_*` for the video and window drivers, `SDL2_render.c` from 2.32.10).
- **Bindings:** SimpleDirectMediaLayer 0.5.0 binds SDL2 only. Every SDL3 call needs new bindings, generated from these headers, or raw `ccall`s. No Julia SDL3 package or JLL exists on 2026-12-02 (§3.1 of the plan).
- **Julia/C bool:** SDL3 `bool` is 1 byte [M 1747]. Declare it `::Bool` in `ccall`, never `::Cint`.

Counts are of call sites in code, with comments and docstrings stripped: 353 in all, of which 284 are function calls and 69 are struct constructors. The task's 99 names, plus `SDL_SaveBMP_RW` and the two raw TTF ccalls, cover them all.

Legend for the "kind" column:
- **U**: unchanged; the same call works.
- **R**: rename only. Constant renames count as R.
- **S**: the signature or the semantics change and the code must change.
- **N**: removed; the successor has another shape.

## 1. Mapping table

### 1.1 Init, hints, timers, misc

| SDL2 | sites (n · functions) | SDL3 (exact) | change | kind |
|---|---|---|---|---|
| `SDL_Init` | 1 · `_start_sdl_video!` (B:98) | `bool SDL_Init(SDL_InitFlags flags)` [H init:236] | int→bool. B:98 tests `== 0`, so it is **inverted**. `SDL_INIT_VIDEO` is still 0x20 [H init:81]. | S |
| `SDL_WasInit` | 1 · `_start_sdl_video!` | `SDL_InitFlags SDL_WasInit(SDL_InitFlags flags)` [H init:282] | none; `!= 0` is still right | U |
| `SDL_Quit` | 1 · `quit_backend!` | `void SDL_Quit(void)` [H init:300] | none | U |
| `SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY,"1")` | 1 · `_open_native_window!` | hint removed [M 839] | Textures default to LINEAR [M 1388]. The per-renderer default is set with `bool SDL_SetDefaultTextureScaleMode(SDL_Renderer*, SDL_ScaleMode)` [H render:2894] (since 3.4.0). An unknown hint name is accepted and silently ignored. | N |
| `SDL_GetTicks` | 3 · `_get_sdl_event_time`, `prepare_held_frames!`, `run_held_frame!` | `Uint64 SDL_GetTicks(void)` [H timer:201], `Uint64 SDL_GetTicksNS(void)` [H timer:213] | u32→u64 [M 2051]. Event timestamps are now in ns [M 369]; see H5. | S |
| `SDL_GetVersion(SDL_version*)` | 2 · `_find_native_window_handle`, `_get_x11_window_id` | `int SDL_GetVersion(void)` [H version:148] | The struct is removed [M 2099]. It was used only to fill `SDL_SysWMinfo`, so it goes away with that. | N |
| env `SDL_VIDEODRIVER=dummy` (not a call) | `run_sdl_window_workload` (WL:16) | `SDL_VIDEO_DRIVER` / `SDL_HINT_VIDEO_DRIVER` [H hints:3617] | Renamed; the old name is still read as a fallback [M 802, 860] | — |
| `SDL_GetError` | 14 · error paths | `const char *SDL_GetError(void)` [H error:158] | none | U |
| `SDL_OpenURL` | 1 · `open_url!` (B:503) | `bool SDL_OpenURL(const char *url)` [H misc:70] | int→bool. Tested `== 0`, so it is **inverted**: success returns false. | S |
| `SDL_RWFromFile` | 1 · `_save_surface_bmp` | `SDL_IOStream *SDL_IOFromFile(const char *file, const char *mode)` [H iostream:278] | rename [M 1637] | R |
| `SDL_SaveBMP_RW(s, rw, 1)` | 1 · `_save_surface_bmp` | `bool SDL_SaveBMP_IO(SDL_Surface*, SDL_IOStream*, bool closeio)` [H surface:618]; simpler: `bool SDL_SaveBMP(SDL_Surface*, const char *file)` [H surface:642] | rename; `closeio` is now bool [M 1870] | R |

### 1.2 Events and input

| SDL2 | sites | SDL3 | change | kind |
|---|---|---|---|---|
| `SDL_PollEvent(ev)` via binding | 2 · `_poll_window_input` (B:5740), `_take_window_size_events!` (B:6015) | `bool SDL_PollEvent(SDL_Event *event)` [H events:1306] | int→bool; `Bool(...)` still works. The loop now ends at the poll sentinel [S events.c:1693-1716]. | U |
| `SDL_PollEvent(C_NULL)` raw `@ccall ::Cint == 1` | 1 · `_has_queued_event` (B:5505) | same | Must be declared `::Bool`; `::Cint` reads undefined upper bytes. | S |
| `SDL_WaitEventTimeout(C_NULL, ms)` raw `@ccall ::Cint == 1` | 1 · `_wait_for_queued_event` (B:5499) | `bool SDL_WaitEventTimeout(SDL_Event *event, Sint32 timeoutMS)` [H events:1360] | same `::Bool` fix; keep `gc_safe=true` | S |
| `SDL_PumpEvents` | 2 · `_take_window_size_events!`, `run_held_frame!` | `void SDL_PumpEvents(void)` [H events:1100] | It also frees the temporary memory of events taken earlier [S events.c:1501]. See H11. | U |
| `SDL_PushEvent` | 3 · `wake_backend!`, `_take_window_size_events!`, `_push_sdl_event!` (WL:104 `== 1`) | `bool SDL_PushEvent(SDL_Event *event)` [H events:1394] | int→bool. In Julia `true == 1` holds, so WL:104 still works. A timestamp of 0 is filled in [M 373]. The event struct is copied [H events:1368-1369]. A `text` pointer is attached to the queued event only if it is SDL temporary memory [S events.c:249-264, 279-289, 1073]; an application buffer is not copied. | U |
| `SDL_PeepEvents` | 3 · `_filter_held_events!` (HF:90,101), `_count_queued_events` (HF:237) | `int SDL_PeepEvents(SDL_Event *events, int numevents, SDL_EventAction action, Uint32 minType, Uint32 maxType)` [H events:1158] | `SDL_FIRSTEVENT`/`SDL_LASTEVENT` become `SDL_EVENT_FIRST`/`SDL_EVENT_LAST` (0/0xFFFF). `SDL_ADDEVENT`, `SDL_PEEKEVENT` and `SDL_GETEVENT` keep their names [H events:1111-1113]. Events added this way skip the filter. | R |
| `SDL_HasEvents(KEYDOWN, MOUSEWHEEL) == SDL_TRUE` | 1 · `has_workload_inputs` | `bool SDL_HasEvents(Uint32 minType, Uint32 maxType)` [H events:1198] | `SDL_TRUE` is removed [M 1779]. The range 0x300..0x403 now also covers `TEXT_EDITING_CANDIDATES`, `SCREEN_KEYBOARD_*`, `KEYBOARD_ADDED/REMOVED` and `MOUSE_ADDED/REMOVED` is outside (0x404/0x405) [H events:170-189]. | R |
| `SDL_RegisterEvents(1)` | 1 · `initialize_backend!` | `Uint32 SDL_RegisterEvents(int numevents)` [H events:1591] | Failure is now 0, not `(Uint32)-1` [M 416]. The code maps both to 0, so it is right by accident. | U |
| `SDL_SetEventFilter(C_NULL,C_NULL)` | 1 · `run_sdl_window_workload` | `void SDL_SetEventFilter(SDL_EventFilter filter, void *userdata)` [H events:1459] | none | U |
| `SDL_SetEventFilter(filter, …)` + `_drop_focus_event` | 1 · `send_workload_inputs!` | callback `typedef bool (SDLCALL *SDL_EventFilter)(void *userdata, SDL_Event *event)` [H events:1415] | The callback must return `Bool` [M 418]. Its body reads `SDL_WINDOWEVENT` and `SDL_WindowEvent.event`, which no longer exist; it must test types `0x20E`/`0x20F`. | S |
| `SDL_GetEventFilter(...) == SDL_TRUE` | 1 · `send_workload_inputs!` | `bool SDL_GetEventFilter(SDL_EventFilter *filter, void **userdata)` [H events:1478] | `SDL_TRUE` becomes `true` | R |
| `SDL_GetModState` | 1 · `_current_modifiers` | `SDL_Keymod SDL_GetModState(void)` [H keyboard:186] | `SDL_Keymod` is Uint16 [H keycode:326]. The bit values are unchanged [H keycode:328-341]; `SDL_KMOD_LEVEL5=0x0004` is new. | U |
| `SDL_StartTextInput()` | 1 · `initialize_backend!` (before any window) | `bool SDL_StartTextInput(SDL_Window *window)` [H keyboard:378] | Text input is now per window and off by default [M 1014-1016]. It must be called for each window that takes text. See H8. | S |
| `SDL_StopTextInput()` | 1 · `quit_backend!` | `bool SDL_StopTextInput(SDL_Window *window)` [H keyboard:511] | per window | S |
| `SDL_GetMouseState(&x,&y)` with `Ref{Cint}` | 3 · `_poll_window_input` (wheel), `_queue_pointer_move!`, `_update_pointer_shape_at_pointer!` | `SDL_MouseButtonFlags SDL_GetMouseState(float *x, float *y)` [H mouse:310] | int*→float* [M 1172]. The button mask bits are unchanged [H mouse:161-172]. | S |
| `SDL_GetMouseState(C_NULL,C_NULL)` | 1 · `prepare_held_frames!` | same | none | U |
| `SDL_GetGlobalMouseState` | 1 · `get_pointer_position` | `SDL_MouseButtonFlags SDL_GetGlobalMouseState(float *x, float *y)` [H mouse:347] | float*. On Wayland it answers (0,0) with no focused window, else coordinates relative to the toplevel [S waylandmouse.c:1333-1357]. | S |
| `SDL_GetMouseFocus` | 1 · `_find_pointer_window` | `SDL_Window *SDL_GetMouseFocus(void)` [H mouse:277] | none | U |
| `SDL_Keysym(...)` ctor | 1 · `_push_workload_event!` (WL:79) | struct removed [M 1031] | `key`, `mod` and `scancode` are now direct fields of `SDL_KeyboardEvent` | N |

**Event constants and fields the code reads** (the SDL3 values are from [H events:84-284]):

| SDL2 (value) | SDL3 (value) | where |
|---|---|---|
| `SDL_QUIT` 0x100 | `SDL_EVENT_QUIT` 0x100 | B:5745, HF:66 |
| `SDL_DISPLAYEVENT` 0x150 | removed. Range `SDL_EVENT_DISPLAY_FIRST..LAST` = 0x151..0x158 [M 379] | B:5748 |
| `SDL_WINDOWEVENT` 0x200 + `.window.event` byte | removed. Each subtype is a top-level type 0x202..0x21A [M 381] | B:5754 (literal 0x200), B:6017, HF:67, WL:27 |
| `SDL_WINDOWEVENT_SHOWN` 1 / `EXPOSED` 3 / `RESIZED` 5 / `SIZE_CHANGED` 6 / `MAXIMIZED` 8 / `RESTORED` 9 / `LEAVE` 11 / `FOCUS_GAINED` 12 / `FOCUS_LOST` 13 / `CLOSE` 14 | `SDL_EVENT_WINDOW_SHOWN` 0x202 / `EXPOSED` 0x204 / `RESIZED` 0x206 / `PIXEL_SIZE_CHANGED` 0x207 (SIZE_CHANGED is removed) / `MAXIMIZED` 0x20A / `RESTORED` 0x20B / `MOUSE_LEAVE` 0x20D / `FOCUS_GAINED` 0x20E / `FOCUS_LOST` 0x20F / `CLOSE_REQUESTED` 0x210 | B:5759-5800, B:6018 (`UInt8(5)`), HF:76-77 (`0x0e`, `(0x03,0x05,0x06)`) |
| `SDL_KEYDOWN`/`KEYUP` 0x300/0x301, `SDL_TEXTINPUT` 0x303 | `SDL_EVENT_KEY_DOWN`/`KEY_UP`/`TEXT_INPUT`, same values | B:5806-5833 |
| `SDL_MOUSEMOTION`/`BUTTONDOWN`/`BUTTONUP`/`WHEEL` 0x400-0x403 | `SDL_EVENT_MOUSE_*`, same values | B:5836-5881 |
| `SDL_POLLSENTINEL` 0x7F00 | `SDL_EVENT_POLL_SENTINEL` 0x7F00 | HF:107 |
| `evt.common.timestamp` u32 ms @+4 | `Uint64 timestamp` in **ns** @+8, after a `Uint32 reserved` @+4 [H events SDL_CommonEvent] | B:5743, HF:72 |
| `evt.window.windowID` @+8, `.event` @+12, `.data1/.data2` @+16/+20 | `windowID` @+16, `data1` @+20, `data2` @+24; no `.event` | B:5757, 5789, HF:73,124 |
| `evt.key.keysym.sym` (Int32), `.keysym.mod`, `.repeat`, `.state` | `key` (SDL_Keycode = **Uint32**) @+28, `mod` u16 @+32, `repeat` bool @+37, `down` bool @+36 [M 387] | B:5807-5827, HF:155 (`+20`), WL:79-83 |
| `evt.text.text` `char[32]` inline | `const char *text` (pointer; the memory is SDL's and temporary) [M 375] | `sdl_to_keypress` (B:620), WL:88-91 |
| `evt.button.button` @+16, `.x/.y` Int32 @+20/+24, `.state` | `button` u8 @+24, `down` bool @+25, `clicks` @+26, `x/y` **float** @+28/+32 | B:5836-5856, HF:131-139, WL:72-75 |
| `evt.motion.state/x/y` (Int32) | `state` u32 @+24, `x/y` float @+28/+32 | B:5858-5867 |
| `evt.wheel.x/y` (Sint32), `preciseX/preciseY` (float) | `x/y` are now float (the precise values); `integer_x/integer_y` Sint32 (since 3.2.12); `mouse_x/mouse_y` float [H events SDL_MouseWheelEvent] | B:5870-5881 |
| `sizeof(SDL_Event)` 56 | 128 (`Uint8 padding[128]`) [H events:1071] | `Vector{SDL_Event}(undef,64)`, memset |
| `SDLK_*` codes (literal Int32 in `sdl_keysym_to_symbol`) | The values are unchanged: `SDLK_SCANCODE_MASK` is `1u<<30` and the letters are lower case [H keycode:62-278]. The type is now Uint32. By default key events carry **unmodified** keycodes [S keyboard.c:481-503]. | B:521-584 |
| `KMOD_*` | `SDL_KMOD_*`, same bits [H keycode:328-345] | B:494-498, WL:121-123 |
| `SDL_SCANCODE_UNKNOWN` | unchanged name | WL:79 |

### 1.3 Windows and displays

| SDL2 | sites | SDL3 | change | kind |
|---|---|---|---|---|
| `SDL_CreateWindow(title, x, y, w, h, flags)` | 1 · `_open_native_window!` (B:727) | `SDL_Window *SDL_CreateWindow(const char *title, int w, int h, SDL_WindowFlags flags)` [H video:1184]; `SDL_Window *SDL_CreateWindowWithProperties(SDL_PropertiesID)` [H video:1409]; `SDL_Window *SDL_CreatePopupWindow(SDL_Window *parent, int offset_x, int offset_y, int w, int h, SDL_WindowFlags flags)` [H video:1260] | x and y are removed [M 2134]. Flags are 64-bit [M 2201]. A window with `TOOLTIP` or `POPUP_MENU` must be a popup, or creation **fails** [S video.c:2412-2421]. See §3. | S |
| `SDL_DestroyWindow` | 1 · `_close_native_window!` | `void SDL_DestroyWindow(SDL_Window*)` [H video:3018] | It destroys child popups recursively [S video.c:4498-4499]. A later destroy of a child then gets "Invalid window" (the object is validated) [S video.c:159-165]. | U |
| `SDL_GetWindowID` | 2 · `_find_pointer_window`, `_open_native_window!` | `SDL_WindowID SDL_GetWindowID(SDL_Window*)` (Uint32) [H video:1466] | none | U |
| `SDL_GetWindowFlags(win) & SDL_WINDOW_SHOWN` | 1 · `_is_native_window_shown` (B:6460) | `SDL_WindowFlags SDL_GetWindowFlags(SDL_Window*)` (Uint64) [H video:1687] | `SDL_WINDOW_SHOWN` is removed [M 2154]. Test `(flags & SDL_WINDOW_HIDDEN) == 0` instead. | S |
| `SDL_GetWindowSize` | 4 · `_native_window_size`, `_is_new_native_size`, `_measure_pixels_per_window_unit`, `_draw_held_bar!` | `bool SDL_GetWindowSize(SDL_Window*, int *w, int *h)` [H video:1874] | Return ignored. The units are window coordinates: points on Wayland and macOS, pixels on X11 and Windows [HD 16-27]. | U |
| `SDL_SetWindowSize` | 2 · `_update_window_geometry!`, `_open_native_window!` | `bool SDL_SetWindowSize(SDL_Window*, int w, int h)` [H video:1850] | Now an asynchronous request [M 2271]. `RESIZED` is always sent, also for our own calls [M 383]. | U |
| `SDL_GetWindowPosition` | 1 · `_adopt_native_position!` | `bool SDL_GetWindowPosition(SDL_Window*, int *x, int *y)` [H video:1813] | Answers the pending position while the window is hidden [S video.c:3086-3093]. For a popup it is relative to the parent [S video.c:1608-1631]. | U |
| `SDL_SetWindowPosition` | 2 · `_update_window_geometry!`, `_open_native_window!` | `bool SDL_SetWindowPosition(SDL_Window*, int x, int y)` [H video:1788] | Asynchronous [M 2271]. On Wayland it fails for a toplevel ("wayland cannot position non-popup windows") [S waylandwindow.c:2859-2889]. `SDL_WINDOWPOS_CENTERED` = `0x2FFF0000\|displayID`, where 0 means the primary display [H video:283-308]. | U |
| `SDL_SetWindowTitle` | 1 · `_update_window_geometry!` | `bool SDL_SetWindowTitle(SDL_Window*, const char*)` [H video:1705] | none | U |
| `SDL_ShowWindow` | 1 · `_show_painted_window!` | `bool SDL_ShowWindow(SDL_Window*)` [H video:2199] | none. Popups are hidden and shown with their parent [H video:1235-1237]. | U |
| `SDL_GetCurrentVideoDriver` | 1 · `_is_x11_video` | `const char *SDL_GetCurrentVideoDriver(void)` [H video:604] | Unchanged, but SDL3 may now pick `"wayland"` (H10) | U |
| `SDL_GetNumVideoDisplays` | 2 · `get_sdl_display_size`, `_read_display_areas` | `SDL_DisplayID *SDL_GetDisplays(int *count)` [H video:630] (free the result with `void SDL_free(void*)` [H stdinc:1432]); `SDL_DisplayID SDL_GetPrimaryDisplay(void)` [H video:644] | Removed [M 2221]. Displays are now IDs, not indices; 0 is invalid. | N |
| `SDL_GetDisplayUsableBounds(index, rect)` | 2 · `get_sdl_display_size` (B:140), `_read_display_areas` (B:6441) | `bool SDL_GetDisplayUsableBounds(SDL_DisplayID displayID, SDL_Rect *rect)` [H video:748] | It takes an **ID, not an index**: index 0 is invalid. int→bool, and both sites test it, so they are **inverted**. | S |
| `SDL_GetWindowDisplayIndex` | 1 · `_update_display_density!` | `SDL_DisplayID SDL_GetDisplayForWindow(SDL_Window*)` [H video:956] | Returns an ID, with 0 for failure; the code tests `< 0` | S |
| `SDL_GetDisplayDPI` | 1 · `_update_display_density!` | removed [M 2218]. Use `float SDL_GetWindowDisplayScale(SDL_Window*)` [H video:999], `float SDL_GetDisplayContentScale(SDL_DisplayID)` [H video:805] or `float SDL_GetWindowPixelDensity(SDL_Window*)` [H video:975] | see H9 | N |
| `SDL_GetWindowWMInfo` (raw, read by offset) | 2 · `_find_native_window_handle`, `_get_x11_window_id` | `SDL_PropertiesID SDL_GetWindowProperties(SDL_Window*)` [H video:1628] + `void *SDL_GetPointerProperty(SDL_PropertiesID, const char*, void*)` [H properties:403] / `Sint64 SDL_GetNumberProperty(...)` [H properties:449] | removed [M 1940]; see §3.2 | N |
| window flags | `_WINDOW_FLAGS_*` (B:672-687) | `SDL_WINDOW_SHOWN` is removed; `ALLOW_HIGHDPI` becomes `HIGH_PIXEL_DENSITY` 0x2000; `SKIP_TASKBAR` becomes `UTILITY` 0x20000; `ALWAYS_ON_TOP` is now 0x10000 (it was 0x8000); `TOOLTIP` 0x40000; `POPUP_MENU` 0x80000; `BORDERLESS` 0x10; `RESIZABLE` 0x20; `HIDDEN` 0x8; new `NOT_FOCUSABLE` 0x80000000 [H video:197-224] | Flags are 64-bit. **`UTILITY` combined with `TOOLTIP` or `POPUP_MENU` is a "conflicting window type"** and creation fails [S video.c:2428-2433]. | — |

### 1.4 Renderer and textures

| SDL2 | sites | SDL3 | change | kind |
|---|---|---|---|---|
| `SDL_CreateRenderer(win, -1, ACCELERATED\|PRESENTVSYNC)` and `(win,-1,0)` | 2 · `_open_native_window!` (B:735,740) | `SDL_Renderer *SDL_CreateRenderer(SDL_Window *window, const char *name)` [H render:273]; `SDL_CreateRendererWithProperties(SDL_PropertiesID)` [H render:337] with `SDL_PROP_RENDERER_CREATE_PRESENT_VSYNC_NUMBER` [H render:343] | The index becomes a name (NULL means automatic). Flags are removed [M 1382]. Vsync is **off by default** [H render:2756]. The software renderer is already in the automatic list [S render.c:110-150], so the fallback is redundant. | S |
| `SDL_CreateSoftwareRenderer` | 3 · `open_offscreen_renderer`, `write_offscreen_frame_with_overlay!`, `write_offscreen_picture_with_overlay!` | `SDL_Renderer *SDL_CreateSoftwareRenderer(SDL_Surface*)` [H render:421] | The signature is the same, but **it now batches** (H3) | U |
| `SDL_DestroyRenderer` | 4 | `void SDL_DestroyRenderer(SDL_Renderer*)` [H render:2646] | none | U |
| `SDL_GetRendererInfo` | 2 · `_is_software_renderer`, `_open_native_window!` | `const char *SDL_GetRendererName(SDL_Renderer*)` [H render:463]; compare with `SDL_SOFTWARE_RENDERER` = `"software"` [H render:75]; vsync is in `SDL_PROP_RENDERER_VSYNC_NUMBER` [H render:556] | Removed [M 1386]. The `ACCELERATED` and `SOFTWARE` flags are gone [M 1462-1463]. | N |
| `SDL_GetRendererOutputSize` | 2 · `_measure_pixels_per_window_unit`, `_draw_held_bar!` | `bool SDL_GetRenderOutputSize(SDL_Renderer*, int *w, int *h)` [H render:600] | README maps it to `SDL_GetCurrentRenderOutputSize` [M 1407], but that one answers the **target's** size [H render:603-606]. `SDL_GetRenderOutputSize` ignores targets, which is the SDL2 meaning here. | R |
| `SDL_RenderSetVSync(r, 0\|1)` | 3 · `_drop_pathological_vsync!` (B:824, tested `== 0`), `_present_held_window!`, `end_held_frames!` | `bool SDL_SetRenderVSync(SDL_Renderer*, int vsync)` [H render:2776] | The B:824 test is **inverted**; the other two ignore the result | 1 S, 2 R |
| `SDL_RenderClear` | 3 | `bool SDL_RenderClear(SDL_Renderer*)` [H render:2110] | none | U |
| `SDL_RenderPresent` | 6 | `bool SDL_RenderPresent(SDL_Renderer*)` [H render:2613] | none | U |
| `SDL_RenderFlush` | 3 · `_copy_surface_box!`, `write_offscreen_*_with_overlay!` | `bool SDL_FlushRenderer(SDL_Renderer*)` [H render:2679] | rename [M 1426]; more call sites are needed (H3) | R |
| `SDL_SetRenderTarget` | 6 · `_copy_target_box!`, `_render_window!`, `_present_held_window!`, `_present_retained_picture!` | `bool SDL_SetRenderTarget(SDL_Renderer*, SDL_Texture*)` [H render:1511] | Viewport, clip and scale are now **per target** and persist across switches [H render:1493-1496, M 1398] | U |
| `SDL_RenderSetScale` | 24 | `bool SDL_SetRenderScale(SDL_Renderer*, float scaleX, float scaleY)` [H render:1898] | per target; **it rescales the clip rect** (H1) | R |
| `SDL_RenderGetScale` | 6 | `bool SDL_GetRenderScale(SDL_Renderer*, float*, float*)` [H render:1918] | rename | R |
| `SDL_RenderSetClipRect` | 7: 3 S (B:1428 `_render_viewport!`, B:4386 `_paint_dirty_rects!`, B:1346 `_clip_restore!(prev)`), 4 R (the NULL ones) | `bool SDL_SetRenderClipRect(SDL_Renderer*, const SDL_Rect*)` [H render:1830] | The clip is kept in scaled units and recomputed on each scale change [S render.c:3289-3304, 3326-3348] [P]. H1. | 3 S, 4 R |
| `SDL_RenderGetClipRect` | 1 · `_clip_current` | `bool SDL_GetRenderClipRect(SDL_Renderer*, SDL_Rect*)` [H render:1851] | SDL3 answers the rect as it was set, where SDL2 divided by the current scale [S render.c:3306-3318]. The code reads it at scale 1, so no difference. | R |
| `SDL_RenderIsClipEnabled(r) == SDL_FALSE` | 1 · `_clip_current` | `bool SDL_RenderClipEnabled(SDL_Renderer*)` [H render:1870] | rename; `SDL_FALSE` becomes `false` | R |
| `SDL_SetRenderDrawColor` | 18 | `bool SDL_SetRenderDrawColor(SDL_Renderer*, Uint8 r, Uint8 g, Uint8 b, Uint8 a)` [H render:1943] | none | U |
| `SDL_SetRenderDrawBlendMode` | 5 | `bool SDL_SetRenderDrawBlendMode(SDL_Renderer*, SDL_BlendMode)` [H render:2074] | `SDL_BlendMode` is Uint32; `NONE`=0 and `BLEND`=1 [H blendmode:54-55] | U |
| `SDL_RenderFillRect(r, SDL_Rect*)` | 14 · `_fill_rounded!`, `_stroke_rounded_ring!`, `_draw_line_span!`, `_paint_dirty_rects!`, `_outline_dirty_rects!`, `_draw_held_bar!`, `_draw_held_control!` | `bool SDL_RenderFillRect(SDL_Renderer*, const SDL_FRect *rect)` [H render:2234] | The int-rect form is gone; it takes **`SDL_FRect` only**. The integer values convert exactly. | S |
| `SDL_RenderFillRectF` | 8 · `_fill_corner_band!`, `_fill_ring_band!`, `_fill_disc!`, `_stroke_ring!` | same as above | rename [M 1424] | R |
| `SDL_RenderCopy(r, t, src, dst)` with `SDL_Rect` | 8 · `_render_element!`, `_render_image!`, `_blit_rgba!`, `_copy_target_box!` ×2, `_render_window!` (B:4669), HF:252, HF:320 | `bool SDL_RenderTexture(SDL_Renderer*, SDL_Texture*, const SDL_FRect *srcrect, const SDL_FRect *dstrect)` [H render:2274] | Rename [M 1408]; **src and dst become `SDL_FRect`** | S |
| `SDL_RenderCopy(r, t, NULL, NULL)` | 2 · `_render_window!` (B:4662), `_present_retained_picture!` (HF:331) | same | rename | R |
| `SDL_RenderCopyF` | 1 · `_render_element!` | same | rename [M 1411] | R |
| `SDL_RenderGeometry` | 4 · `_fill_thick_line!`, `_fill_triangle!`, `_fill_polygon!`, `_fill_arc_band!` | `bool SDL_RenderGeometry(SDL_Renderer*, SDL_Texture*, const SDL_Vertex *vertices, int num_vertices, const int *indices, int num_indices)` [H render:2460] | Same signature. `SDL_Vertex.color` is now `SDL_FColor` (H6). | R |
| `SDL_CreateTexture(r, RGBA8888, TARGET, w, h)` | 2 · `_ensure_ss_target!`, `_ensure_scratch_texture!` | `SDL_Texture *SDL_CreateTexture(SDL_Renderer*, SDL_PixelFormat format, SDL_TextureAccess access, int w, int h)` [H render:648] | The default blend mode is now **BLEND** for alpha formats (it was NONE) [S render.c:1537, M 1388] [P]. The default scale mode is LINEAR [P]. H4. | S |
| `SDL_CreateTextureFromSurface` | 3 · `_render_element!`, `_blit_rgba!`, `_make_held_texture` | `SDL_Texture *SDL_CreateTextureFromSurface(SDL_Renderer*, SDL_Surface*)` [H render:676] | none (the scale mode is LINEAR; H2) | U |
| `SDL_DestroyTexture` | 8 | `void SDL_DestroyTexture(SDL_Texture*)` [H render:2630] | none | U |
| `SDL_QueryTexture(t, NULL, NULL, &w, &h)` | 2 · `_render_element!`, `_ensure_scratch_texture!` | `bool SDL_GetTextureSize(SDL_Texture*, float *w, float *h)` [H render:996], or `SDL_PROP_TEXTURE_WIDTH_NUMBER`/`HEIGHT_NUMBER` via `SDL_GetTextureProperties` [H render:935-941] | Removed [M 1390]; the sizes come back as float | S |
| `SDL_SetTextureBlendMode` / `SDL_GetTextureBlendMode` | 3 / 1 · `_copy_target_box!` | `bool SDL_SetTextureBlendMode(SDL_Texture*, SDL_BlendMode)` [H render:1240], `bool SDL_GetTextureBlendMode(SDL_Texture*, SDL_BlendMode*)` [H render:1256] | none | U |
| `SDL_SetTextureScaleMode(t, SDL_ScaleModeNearest\|Linear)` | 2 · `_render_element!` | `bool SDL_SetTextureScaleMode(SDL_Texture*, SDL_ScaleMode)` [H render:1276] | Constants are renamed to `SDL_SCALEMODE_NEAREST`=0 and `SDL_SCALEMODE_LINEAR`=1 [H surface:87-93, M 1457] | R |
| `SDL_TEXTUREACCESS_TARGET`, `SDL_PIXELFORMAT_RGBA8888`/`ARGB8888`/`RGBA32` | — | same names and values (`ARGB8888`=0x16362004, `RGBA8888`=0x16462004) [H pixels:607-693] | none | — |

### 1.5 Surfaces and pixels

| SDL2 | sites | SDL3 | change | kind |
|---|---|---|---|---|
| `SDL_CreateRGBSurface(0, w, h, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000)` | 2 · `_downsample_surface`, `open_offscreen_renderer` | `SDL_Surface *SDL_CreateSurface(int width, int height, SDL_PixelFormat format)` [H surface:173] with `SDL_PIXELFORMAT_ARGB8888` (from the masks [M 1841]) | Merged into one function [M 1807] | S |
| `SDL_CreateRGBSurfaceWithFormat(0, w, h, 32, ARGB8888)` | 1 · `_render_text_surface` | `SDL_CreateSurface(w, h, SDL_PIXELFORMAT_ARGB8888)` | the flags and depth arguments are dropped | S |
| `SDL_CreateRGBSurfaceFrom(pixels, w, h, 32, pitch, 0xFF, 0xFF00, 0xFF0000, 0xFF000000)` | 2 · `_blit_rgba!`, `_make_glyph_cursor` | `SDL_Surface *SDL_CreateSurfaceFrom(int width, int height, SDL_PixelFormat format, void *pixels, int pitch)` [H surface:203] with `SDL_PIXELFORMAT_ABGR8888` (= `RGBA32` on little-endian [H pixels:693]) | The parameter order changes [M 1808] | S |
| `SDL_FreeSurface` | 15 | `void SDL_DestroySurface(SDL_Surface*)` [H surface:219] | rename [M 1862] | R |
| `SDL_DuplicateSurface` | 1 · `write_offscreen_frame_with_overlay!` | `SDL_Surface *SDL_DuplicateSurface(SDL_Surface*)` [H surface:1069] | none (but see H3) | U |
| `SDL_ConvertSurfaceFormat(s, fmt, 0)` | 2 · `_read_surface_alpha`, `decode_sdl_image` | `SDL_Surface *SDL_ConvertSurface(SDL_Surface *surface, SDL_PixelFormat format)` [H surface:1120] | renamed and the flags argument dropped [M 1805, 1859] | S |
| `SDL_FillRect` | 1 · `_render_text_surface` | `bool SDL_FillSurfaceRect(SDL_Surface *dst, const SDL_Rect *rect, Uint32 color)` [H surface:1301] | rename [M 1860] | R |
| `SDL_MapRGBA(surface->format, r, g, b, a)` | 1 · `_render_text_surface` (B:1163) | `Uint32 SDL_MapSurfaceRGBA(SDL_Surface*, Uint8 r, Uint8 g, Uint8 b, Uint8 a)` [H surface:1655]; or `SDL_MapRGBA(const SDL_PixelFormatDetails*, const SDL_Palette*, …)` [H pixels:1372] | `surface->format` is now an enum, not a pointer [M 1786, 1248] | S |
| `SDL_SetSurfaceBlendMode` | 1 | `bool SDL_SetSurfaceBlendMode(SDL_Surface*, SDL_BlendMode)` [H surface:942] | none | U |
| `SDL_BlitSurface` | 1 | `bool SDL_BlitSurface(SDL_Surface *src, const SDL_Rect *srcrect, SDL_Surface *dst, const SDL_Rect *dstrect)` [H surface:1402] | `dstrect` is const and no longer filled in; the code does not read it | U |
| `unsafe_load(::Ptr{SDL_Surface})`: `.w .h .pitch .pixels .format` | B:1149,1163,4466,4720,4727,6265,6582 | `struct SDL_Surface { flags u32; format u32 enum; w; h; pitch; void *pixels; int refcount; void *reserved; }` [H surface] | The offsets change: SDL2 had pixels @+32, SDL3 has it @+24. Fine with regenerated bindings; `.format` is an enum. | — |
| `SDL_Color(r,g,b,a)` | 6: 2 U (glyph colour, `_render_text_surface`, `make_glyph_cursor_pixels`), 4 S (vertex colour) | `SDL_Color {Uint8 r,g,b,a}` [H pixels:1112]; `SDL_FColor {float r,g,b,a}` [H pixels:1126] | The vertex colour must be `SDL_FColor` in 0..1 | 2 U, 4 S |
| `SDL_Vertex(pos, color, tex)` | 10 · the four geometry fillers | `struct SDL_Vertex { SDL_FPoint position; SDL_FColor color; SDL_FPoint tex_coord; }` [H render:89-94] | colour is float [M 1400] | S |
| `SDL_Rect` / `SDL_FRect` / `SDL_FPoint` | 29 / 9 / 14 | unchanged structs [H rect] | About 20 of the `SDL_Rect`s feed `SDL_RenderTexture`/`SDL_RenderFillRect` and must become `SDL_FRect`. Those that feed a clip stay `SDL_Rect` (B:4384 feeds both). | U |

### 1.6 Cursors

| SDL2 | sites | SDL3 | change | kind |
|---|---|---|---|---|
| `SDL_CreateSystemCursor` | 3 · `_get_shape_cursor!`, `_make_glyph_cursor` | `SDL_Cursor *SDL_CreateSystemCursor(SDL_SystemCursor id)` [H mouse:690] | The constants are renamed and keep their values [M 1186-1196, H mouse:99-110]: `ARROW`→`DEFAULT`, `IBEAM`→`TEXT`, `WAIT`→`WAIT`, `SIZEWE`→`EW_RESIZE`, `SIZENS`→`NS_RESIZE`, `HAND`→`POINTER`, `NO`→`NOT_ALLOWED` | U (+constants R) |
| `SDL_CreateColorCursor` | 1 · `_make_glyph_cursor` | `SDL_Cursor *SDL_CreateColorCursor(SDL_Surface *surface, int hot_x, int hot_y)` [H mouse:622] | The signature is the same. A surface with alternate images (`SDL_AddSurfaceAlternateImage`) is the 100% image, used when `SDL_HINT_MOUSE_DPI_SCALE_CURSORS` is on [H mouse:593-597, hints:2726]. How a plain pre-scaled surface is sized on Wayland or macOS is [T]. | U |
| `SDL_SetCursor` | 1 | `bool SDL_SetCursor(SDL_Cursor*)` [H mouse:710] | none | U |
| `SDL_FreeCursor` | 1 · `_free_shape_cursors!` | `void SDL_DestroyCursor(SDL_Cursor*)` [H mouse:760] | rename [M 1177] | R |

### 1.7 SDL_ttf

| SDL2_ttf | sites | SDL3_ttf 3.2.2 | change | kind |
|---|---|---|---|---|
| `TTF_Init` | 4: 1 tested (`@assert TTF_Init() == 0`, B:5234), 3 ignored | `bool TTF_Init(void)` [H ttf:131] | int→bool [TM]. The tested site is **inverted, and the assert fires**. It is reference counted and must be paired with `TTF_Quit`. | 1 S, 3 U |
| `TTF_WasInit` | 1 · `make_glyph_cursor_pixels` | `int TTF_WasInit(void)` (a count) [H ttf:2824] | none | U |
| `TTF_Quit` | 1 | `void TTF_Quit(void)` [H ttf:2800] | none | U |
| `TTF_OpenFont(path, int)` | 2 · `_get_font`, `_get_fallback_font` | `TTF_Font *TTF_OpenFont(const char *file, float ptsize)` [H ttf:153] | ptsize is now float. The default DPI is still 72, so points equal pixels [H ttf:205-209]. | U |
| `TTF_CloseFont` | 1 · `quit_backend!` | `void TTF_CloseFont(TTF_Font*)` [H ttf:2778] | none | U |
| `TTF_SetFontHinting(f, 4)` | 1 · `_set_layout_rendering!` | `void TTF_SetFontHinting(TTF_Font*, TTF_HintingFlags)` [H ttf:593] | `TTF_HINTING_LIGHT_SUBPIXEL` = 4 still (INVALID=-1, NORMAL=0, …) [H ttf:561-566] | U |
| `TTF_FontAscent` | 1 · `_get_glyph_geometry` | `int TTF_GetFontAscent(const TTF_Font*)` [H ttf:764] | rename [TM] | R |
| `TTF_FontHeight` | 1 · `_get_glyph_geometry` | `int TTF_GetFontHeight(const TTF_Font*)` [H ttf:750] | rename [TM] | R |
| `TTF_GlyphMetrics32` (raw ccall `::Cint`, `status == 0`) | 1 · `_get_glyph_geometry` (B:1091) | `bool TTF_GetGlyphMetrics(TTF_Font*, Uint32 ch, int *minx, int *maxx, int *miny, int *maxy, int *advance)` [H ttf:1174] | Rename [TM]. Declare it `::Bool`; the `== 0` test is **inverted**. The geometry the code derives from it (pen origin and baseline) encodes SDL2_ttf layout behaviour, so it needs a pixel test [T]. | S |
| `TTF_RenderGlyph32_Blended` (raw ccall) | 1 · `_render_glyph` | `SDL_Surface *TTF_RenderGlyph_Blended(TTF_Font*, Uint32 ch, SDL_Color fg)` [H ttf:1580] | Rename [TM]. It answers a 32-bit ARGB surface [H ttf:1556-1557]. | R |
| `LibSDL2.libsdl2_ttf` library handle | B:1091,1109 | an SDL3_ttf library | the JLL or binding changes | — |

### 1.8 SDL_image

| SDL2_image | sites | SDL3_image | change | kind |
|---|---|---|---|---|
| `IMG_Load` | 2 · `write_offscreen_picture_with_overlay!`, `decode_sdl_image` | `SDL_Surface *IMG_Load(const char *file)` [H image:178] | none | U |
| `IMG_SavePNG` | 4 · `write_image` (B:4880 `!= 0`), `write_offscreen_frames!` (B:5086), `write_offscreen_frame_with_overlay!` (B:5190), `write_offscreen_picture_with_overlay!` (B:5219), all `== 0 \|\| error` | `bool IMG_SavePNG(SDL_Surface *surface, const char *file)` [H image:1906] | int→bool. **All 4 are inverted and error on success.** | S |

### 1.9 Raw ccalls to non-SDL libraries (they stay, but their inputs change)

| call | site | under SDL3 |
|---|---|---|
| `eglGetCurrentDisplay`/`eglGetCurrentSurface(EGL_DRAW)`/`eglQuerySurface(…, EGL_BUFFER_AGE_EXT)` | `_egl_buffer_age` (B:4296) | Unchanged API. SDL3 always batches, and SDL asks for `SDL_FlushRenderer` before any direct graphics call [M 1363-1368]. The query must follow a flush, or the current context can still belong to another window's renderer [T]. The GL driver is still first in the order on Linux [S render.c:110-150]. A `vulkan` or `gpu` renderer has no EGL/GLX context, and the code falls back to a full copy. |
| `glXGetCurrentDisplay`/`glXGetCurrentDrawable`/`glXQueryDrawable(GLX_BACK_BUFFER_AGE_EXT)` | `_glx_buffer_age` | same note |
| `XGetWindowAttributes`/`XSetWindowBackground`/`XFlush` | `_set_x11_window_background!` | The handles now come from `SDL_PROP_WINDOW_X11_DISPLAY_POINTER` and `SDL_PROP_WINDOW_X11_WINDOW_NUMBER` (§3.2). The code is dead under native Wayland (H10). |
| objc runtime: swizzle `canBecomeKeyWindow` on class `"SDLWindow"` | `_install_key_window_answer!` | **The SDL3 class is `SDL3Window`** [S cocoawindow.m:76,94]. `objc_getClass("SDLWindow")` answers NULL and the install returns false silently. SDL3's own `canBecomeKeyWindow` already answers NO for `TOOLTIP` and `NOT_FOCUSABLE` [S cocoawindow.m:117-125], so `SDL_WINDOW_NOT_FOCUSABLE` replaces the swizzle. The NSWindow comes from `SDL_PROP_WINDOW_COCOA_WINDOW_POINTER`. |
| `NSApplication setActivationPolicy:` | `_macos_drop_activation_policy_to_accessory!` | no SDL dependency | 

## 2. Silent hazards (they compile and run, and behave wrong)

Ordered by blast radius. "Sites" names the lines to change.

**H1. Clip rect × render scale (redesign, not a rename).**
- What SDL3 does: it keeps the clip in the coordinates of the scale that was in force when the clip was set. Each `SDL_SetRenderScale` recomputes the pixel clip from it [S render.c:481-489, 3289-3304, 3326-3348].
- What SDL2 did: it froze the clip in pixels at the moment it was set [SDL2 2.32.10 render.c:2527-2545].
- SDL3 multiplies x and y as well as w and h, so the clip **moves** as well as grows [S render.c:485-488].
- Measured [P]:

  | case | SDL2 2.32.10 | SDL3 3.4.20 |
  |---|---|---|
  | clip (0,0,10,10) at scale 1, then scale 4, full fill | 100 pixels | 1600 pixels |
  | clip (10,10,10,10) at scale 1, then scale 4, full fill | 100 pixels; (15,15) set, (45,45) not | 1600 pixels; (15,15) **not** set, (45,45) set |

  SDL3 placed the clip at (40,40,40,40).
- Where the code depends on the SDL2 behaviour: `_render_viewport!` (B:1425-1438) and `_paint_dirty_rects!` (B:4384-4389) both set a device-pixel clip at scale 1 and then raise the scale. Under SDL3 every viewport clip and dirty-rect clip is multiplied by `ratio × ss × viewport scale`, in position as well as size.
- The effect:
  - The background fill of a dirty rect, done at scale 1, still lands in the right place.
  - The content drawn after the scale goes up is clipped to a rect k times further from the origin. A dirty rect or viewport away from (0,0) loses its own content and gets painted somewhere else.
  - Nothing fails.
- Fix options:
  - Set the clip after the scale, in scaled units. This rounds to whole scaled units, which the code avoids today.
  - Or draw at scale 1 and scale the coordinates in Julia.
  - Or use one render target per clip.

**H2. Default texture filtering is linear everywhere.**
- The removed hint applied only after the first window opened. SDL3 makes every texture LINEAR [M 839, 1388] [P].
- Kept: the supersampled target is downsampled linearly, as the code needs.
- Changed: offscreen renders (`write_image`, `record_video`) in a process that opened no window first got NEAREST under SDL2, because the hint was never set. They now get LINEAR for every image texture (`_blit_rgba!`, `_render_image!`). Reference PNGs made that way differ [T].
- Text already sets its mode explicitly (`_render_element!`).
- Fix: call `SDL_SetDefaultTextureScaleMode(r, SDL_SCALEMODE_NEAREST)` on software renderers [H render:2894] if pixel parity matters.

**H3. The software renderer now batches, so the surface reads stale pixels.**
- SDL2's `SDL_CreateSoftwareRenderer` had batching off (the renderer is calloc'ed and never set) [SDL2 render.c:1146-1179]. SDL3 always batches [M 1363].
- Measured [P]: zero pixels drawn before `SDL_FlushRenderer`.
- Sites that read `off.surface` with no flush first:
  - `_offscreen_output_surface` and `_downsample_surface` (B:4828, via `write_image` B:4874 and `write_offscreen_frames!` B:5078);
  - `write_offscreen_frame_with_overlay!` (B:5171-5172, including `SDL_DuplicateSurface`);
  - `IMG_SavePNG(off.surface)` when S = 1.
- The output is blank or partial PNGs with no error. Add `SDL_FlushRenderer` before every read.

**H4. Target textures blend by default.**
- `SDL_CreateTexture` with an alpha format now defaults to `SDL_BLENDMODE_BLEND`; SDL2 gave NONE [S render.c:1537] [P: SDL2 0, SDL3 1].
- Affected copies: `res.target` → window (`_render_window!` B:4662/4669, HF:252, HF:331) and the scratch texture.
- `_copy_target_box!` saves and restores NONE explicitly, so it shows the code assumes NONE.
- Any target pixel with alpha < 255 now blends over a stale back buffer. Set NONE right after creation in `_ensure_ss_target!` and `_ensure_scratch_texture!`.

**H5. Event layout: the hard-coded numbers and offsets no longer match.**
- The `SDL_Event` union is 128 bytes and the common header is `type u32, reserved u32, timestamp u64 ns` [H events SDL_CommonEvent].
- `SdlHeldFrames.jl` reads by byte offset, and every offset moves:

  | field | SDL2 offset | SDL3 offset | effect if left at the SDL2 offset |
  |---|---|---|---|
  | ticks | +4 | (+4 is `reserved`, always 0) | `ticks < started_ticks` is always true, so every pointer event is kept and Stop/Quit clicks are never seen |
  | window | +8 | +16 | reads the low half of the timestamp |
  | window-event subtype | +12 | (none: the type is the subtype) | |
  | button | +16 | +24 | |
  | x, y | +20/+24 Int32 | +28/+32 float | |
  | key | +20 | +28 | Escape is never matched |

- Constants that never match again: `_SDL_WINDOW_EVENT = 0x200`, `_SDL_WINDOW_CLOSE = 0x0e`, `_SDL_WINDOW_SHOWN_AGAIN`.
- In `SdlBackend.jl`, the literals `0x00000200` (B:5754, B:6017), `UInt8(5)` (B:6018) and `SDL_DISPLAYEVENT` (0x150) never match. Window close, resize, focus, expose and display changes are dropped with no error.
- `_get_sdl_event_time` subtracts the ns timestamp from ms ticks, which gives wrong event times. Use `SDL_GetTicksNS()`.
- `_HeldFrames.started_ticks::UInt32 = SDL_GetTicks()` throws `InexactError` after 49.7 days.

**H6. Synthetic events are silently zeroed.**
- `_make_sdl_event` (WL:96) fills only the keywords that are field names, so the rest are dropped without a warning:
  - `SDL_KeyboardEvent` no longer has `state` or `keysym`, so `key`, `mod` and `down` stay 0.
  - `SDL_MouseButtonEvent.state` became `down`, so every synthetic button event is a release.
- The workload, and the precompile workload that it drives, then exercise nothing.
- Text events need a `const char*` whose memory outlives the queue. `SDL_PushEvent` copies the event struct [H events:1368-1369]; a pointer to an application buffer is not copied or owned [S events.c:249-264, 279-289]. The Julia buffer must stay rooted until the event is read.

**H7. Bool returns tested with SDL2 int idioms.**
- In Julia `true == 0` is false, so every `== 0` success test on a function that now returns `bool` is inverted, and so is every `!= 0` failure test.
- Inverted and **silent** (5):
  - `get_sdl_display_size` B:141 (always falls back to 1280×720);
  - `_read_display_areas` B:6441 (skips every display);
  - `open_url!` B:503;
  - `_drop_pathological_vsync!` B:824 (the wrong warning);
  - `_get_glyph_geometry` B:1094 (it answers `nothing` for every glyph, so **no text is drawn**).
- Inverted and **loud** (5): `@assert TTF_Init()==0` B:5234; the four `IMG_SavePNG` tests (B:4880, 5086, 5190, 5219).
- Inverted and **mixed** (1): `_start_sdl_video!` B:98 answers false when init succeeded.
  - Loud through `@assert` in `initialize_backend!` (B:5233) when that runs first.
  - Silent through `get_sdl_display_size`, which then answers 1280×720.
- Right by accident (2): `SDL_PushEvent(...) == 1` WL:104; `SDL_RegisterEvents` failure mapping B:5250.
- Unchanged (2): `SDL_WasInit != 0` and `TTF_WasInit == 0`, which return counts or flags.
- Removed functions (4): `SDL_GetRendererInfo == 0` ×2 and `SDL_GetWindowWMInfo` ×2 (they go away).
- Raw `ccall`s declared `::Cint` on functions that now return `bool` read undefined upper bytes [M 1747]: `_has_queued_event` B:5505, `_wait_for_queued_event` B:5499, `TTF_GetGlyphMetrics` B:1091. Declare them `::Bool`.
- The display index 0 is also an invalid `SDL_DisplayID`, so B:140 fails even after the test is fixed. Use `SDL_GetPrimaryDisplay()` and `SDL_GetDisplays()`, and `SDL_free` the array.

**H8. Text input is per window and off by default.**
- `SDL_StartTextInput()` with no window, at `initialize_backend!` before any window exists, has no SDL3 equivalent [M 1014-1016, H keyboard:378].
- A port that drops it, or passes NULL, gets no `SDL_EVENT_TEXT_INPUT` and typing is dead. Call it for each window when the window opens.
- Starting text input may bring up an IME, which can swallow key down and key up events [M 1014].

**H9. High-DPI semantics.**
- `_measure_pixels_per_window_unit` (render output over window size) still works, because SDL3 defines the same ratio as `SDL_GetWindowPixelDensity` [H video:975] [HD 8].
  - Keep `SDL_GetRenderOutputSize`; **do not** use `SDL_GetCurrentRenderOutputSize`, the README's suggestion [M 1407], which answers the active target's size [H render:603-606].
  - Under SDL3 `_draw_held_bar!` runs with the window as the target, so either works there, but the measure runs right after creation.
- `SDL_WINDOW_HIGH_PIXEL_DENSITY` replaces `ALLOW_HIGHDPI` [M 2264]. Without it, Wayland and macOS give 1 pixel per point (a blurry upscale) [HD 8, 16-27].
- Window units:
  - X11 and Windows: pixels, with pixel density 1. The user scale comes only from `SDL_GetWindowDisplayScale` [HD 16-27].
  - Wayland and macOS: points, with pixel density equal to the scale.
- `_update_display_density!` phase 4 (`SDL_GetDisplayDPI / 96`) becomes `SDL_GetWindowDisplayScale(win)` [M 2218, H video:999]. On X11 that value is built from XSETTINGS, `Xft.dpi` or `GDK_SCALE` [S x11modes.c:51-140], so it can replace the `xrdb -query` probe (phase 2).
- `get_sdl_display_size` / `_read_display_areas` divide usable bounds (window units) by the unit ratio; that stays right.
- Watch `SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED` and `SDL_EVENT_WINDOW_DISPLAY_SCALE_CHANGED` [HD 6-10]. SDL2 had no equivalent, so a window moved between screens keeps a stale density.

**H10. SDL3 can choose native Wayland.**
- The X11 bootstrap is preceded by `Wayland_preferred_bootstrap`, which wins when the compositor offers `wp_fifo_manager_v1` [S video.c:83-97, waylandvideo.c:516-537]. SDL2 used X11/XWayland.
- Under Wayland:
  - `_is_x11_video` is false, so the xrandr monitor split and `_set_x11_window_background!` switch off;
  - `SDL_SetWindowPosition` on a toplevel fails [S waylandwindow.c:2889];
  - `SDL_GetGlobalMouseState` answers (0,0) with no focus [S waylandmouse.c:1338-1353].
- The current scheme (borderless toplevels placed by global coordinates for menus and tooltips) cannot work there.
- Force X11 with `SDL_HINT_VIDEO_DRIVER` / env `SDL_VIDEO_DRIVER=x11` [M 860], or move to `SDL_CreatePopupWindow` (§3).

**H11. Re-queued text events.**
- `SDL_EVENT_TEXT_INPUT.text` points into SDL temporary memory. That memory moves to the thread when the event is taken and is freed at the next pump [S events.c:312-331, 1497-1501].
- It is reattached only if the event is re-added before the next pump, on the same thread [S events.c:249-264, 1073].
- Today's order is safe:
  - `_take_window_size_events!` pumps, polls up to the sentinel, then pushes.
  - `_filter_held_events!` uses GET, then ADD, with no pump in between.
- Any pump inserted between the take and the re-add leaves a dangling `text` pointer. Mark this invariant in the code.

**H12. Frame pacing.**
- `SDL_CreateRenderer` has no vsync flag, and vsync now defaults to off [H render:2756].
- A port that drops `SDL_RENDERER_PRESENTVSYNC` silently gets tearing and an unthrottled present. `_drop_pathological_vsync!` then measures fast presents and does nothing.
- Pass `SDL_PROP_RENDERER_CREATE_PRESENT_VSYNC_NUMBER = 1` [H render:343], or call `SDL_SetRenderVSync(r, 1)`.

**H13. Popups under the current scheme.**
- These fail loudly, not silently, but they are listed here for completeness:
  - `_WINDOW_FLAGS_TOOLTIP` and `_POPUP` passed to `SDL_CreateWindow` fail. A tooltip or popup menu needs a parent [S video.c:2418-2421].
  - The `SKIP_TASKBAR` (now `UTILITY`) plus `TOOLTIP`/`POPUP_MENU` combination is a conflicting type [S video.c:2428-2433].
  - The `dummy` and `offscreen` video drivers have no popup support (`SDL_Unsupported`) [S video.c:2413-2416; `device_caps` set only in x11, wayland, cocoa and windows]. So `run_sdl_window_workload` (`SDL_VIDEODRIVER=dummy`) cannot create a popup.

**H14. Mouse coordinates are float.**
- `Int(evt.button.x)` and similar calls throw `InexactError` only when a coordinate is fractional: on Wayland with fractional scaling, or with a touchpad wheel. So the failure is intermittent.
- Use `round`. `SDL_GetMouseState` with `Ref{Cint}` through a raw ccall would reinterpret float bits as integers.

**H15. SDL_Vertex colour is float.**
- `SDL_Vertex(pos, SDL_Color(r,g,b,a), z)` must become `SDL_FColor(r/255, …)` [M 1400]. A binding with typed fields raises a `MethodError`; raw memory would be silently wrong.

**H16. Lower-risk semantic notes.**
- Render state is per target [H render:1493-1496]. After `SDL_SetRenderTarget(r, NULL)` the window keeps its own last scale and clip. The code always leaves the window at scale 1 and with no clip, by convention only.
- `SDL_EVENT_WINDOW_RESIZED` is always sent, also for `SDL_SetWindowSize` [M 383], which `_is_new_native_size` already handles.
- Window operations are asynchronous [M 2271]. `_adopt_native_position!` can adopt a stale or pending position. `SDL_SyncWindow` [H video:2391] or `SDL_HINT_VIDEO_SYNC_WINDOW_OPERATIONS` [H hints:3797] restore the SDL2-like behaviour.
- Thread contract:
  - The SDL3 headers mark the render calls "should only be called on the main thread" (for example `SDL_SetRenderVSync` [H render:2770]).
  - They mark TTF glyph calls "should be called on the thread that created the font" (for example `TTF_GetGlyphMetrics` [H ttf:1169] and `TTF_RenderGlyph_Blended` [H ttf:1571]).
  - The code renders offscreen on any thread ("runs on any thread, such as the thread of a code unit", B:4767-4768) and shares `_font_cache` across threads.
  - Whether SDL3 enforces any of this, or only documents it, is [T].

## 3. Popups and the native handle

### 3.1 `SDL_CreatePopupWindow` contract [H video:1186-1260] (implementation in [S])

- **Signature**: `SDL_Window *SDL_CreatePopupWindow(SDL_Window *parent, int offset_x, int offset_y, int w, int h, SDL_WindowFlags flags);`
- **Required flags**: at least one of `SDL_WINDOW_TOOLTIP` (no input events) or `SDL_WINDOW_POPUP_MENU`.
  - Ignored: `MINIMIZED`, `MAXIMIZED`, `FULLSCREEN`, `BORDERLESS`.
  - **Fail**: `UTILITY` and `MODAL`.
  - Only one type flag may be set [S video.c:2428-2433].
  - Without TOOLTIP or MENU the call errors [S video.c:2626-2629].
  - It is a thin wrapper over `SDL_CreateWindowWithProperties`, with the properties PARENT_POINTER, X, Y, WIDTH, HEIGHT and FLAGS [S video.c:2620-2640].
- **Parent**: must be non-NULL and valid. It may be a toplevel or another popup.
- **Offset frame**: relative to the origin of the parent window, in the parent's window coordinates (points on Wayland and macOS, pixels on X11 and Windows).
  - Nested popups add up their parents' offsets up to the toplevel [S video.c:1608-1631].
  - `SDL_GetWindowPosition` and `SDL_SetWindowPosition` on a popup use the same parent-relative frame [S video.c:3051-3098, x11window.c:224-262]. The header does not say this for Set/Get.
  - So the backend must convert from its global logical coordinates to parent-relative window units.
- **Focus**:
  - A tooltip takes no input.
  - "The topmost popup menu will implicitly gain the keyboard focus". Opt out with `SDL_WINDOW_NOT_FOCUSABLE`, with `SDL_PROP_WINDOW_CREATE_FOCUSABLE_BOOLEAN=false`, or later with `bool SDL_SetWindowFocusable(SDL_Window*, bool)` [H video:2791].
  - On Cocoa, `TOOLTIP` and `NOT_FOCUSABLE` make `canBecomeKeyWindow` answer NO [S cocoawindow.m:117-125].
- **Screen edges**: by default "constrained to keep the entire window within display bounds".
  - Turn this off with `SDL_PROP_WINDOW_CREATE_CONSTRAIN_POPUP_BOOLEAN=false`. That needs `SDL_CreateWindowWithProperties`; `SDL_CreatePopupWindow` cannot pass it.
  - The constraint slides; it never flips to the other side of the anchor:

    | driver | behaviour |
    |---|---|
    | X11 | clamps to `SDL_GetDisplayBounds` of the toplevel's display, the **full bounds, not the usable bounds**, so a panel or taskbar is not avoided [S x11window.c:224-262] |
    | Wayland | `xdg_positioner` with the anchor rect set to the parent, gravity BOTTOM_RIGHT, `SLIDE_X\|SLIDE_Y`; the compositor decides [S waylandwindow.c:1965-1982] |
    | Cocoa | clamps to the NSScreen frame [S cocoawindow.m:2461-2470] |
    | Windows | `WIN_ConstrainPopup` [S windowswindow.c:624] |

  - The backend's own work-area placement (`_get_display_areas`) stays the authority. Keep the default constraint as a backstop.
- **Hints and properties**:
  - No hint is specific to popups.
  - On X11, popups are override-redirect, with `_NET_WM_WINDOW_TYPE_TOOLTIP` or `_POPUP_MENU` [S x11window.c:660, 827-829].
  - `SDL_HINT_X11_WINDOW_TYPE` applies to normal windows only [H hints:4545-4558].
  - `SDL_HINT_VIDEO_SYNC_WINDOW_OPERATIONS` makes repositioning synchronous.
- **Lifecycle**:
  - Hiding or destroying the parent recursively hides or destroys its popups. Popups that were not hidden explicitly come back when the parent shows.
  - A popup cannot be minimized, maximized, made fullscreen, raised, flashed, made modal, made the parent of a toplevel, or used to grab input.
  - Popups have no decorations and no taskbar or alt-tab entry.
  - `SDL_DestroyWindow(parent)` destroys the children [S video.c:4498-4499], so `_close_native_window!` of a popup after its parent hits an invalid handle.
- **Platforms**: Windows, macOS (Cocoa), X11 and Wayland [M 2199]. dummy and offscreen: unsupported, NULL [S video.c:2413-2416].

### 3.2 `SDL_GetWindowWMInfo` replacement

The call becomes `SDL_PropertiesID p = SDL_GetWindowProperties(win)` [H video:1628], followed by `SDL_GetPointerProperty(p, name, NULL)` [H properties:403] or `SDL_GetNumberProperty(p, name, 0)` [H properties:449]. The subsystem is read from `SDL_GetCurrentVideoDriver()`, or from which property is non-NULL.

| platform | property (string) | type | header |
|---|---|---|---|
| X11 | `SDL_PROP_WINDOW_X11_DISPLAY_POINTER` ("SDL.window.x11.display") | `Display*` | [H video:1662] |
| X11 | `SDL_PROP_WINDOW_X11_SCREEN_NUMBER` ("SDL.window.x11.screen") | int | [H video:1663] |
| X11 | `SDL_PROP_WINDOW_X11_WINDOW_NUMBER` ("SDL.window.x11.window") | `Window` XID, as Sint64 | [H video:1664] |
| Wayland | `SDL_PROP_WINDOW_WAYLAND_DISPLAY_POINTER` ("SDL.window.wayland.display") | `wl_display*` | [H video:1653] |
| Wayland | `SDL_PROP_WINDOW_WAYLAND_SURFACE_POINTER` ("SDL.window.wayland.surface") | `wl_surface*` | [H video:1654] |
| Wayland | `…_XDG_SURFACE_POINTER`, `…_XDG_TOPLEVEL_POINTER`, `…_XDG_POPUP_POINTER`, `…_XDG_POSITIONER_POINTER`, `…_VIEWPORT_POINTER`, `…_EGL_WINDOW_POINTER` | xdg objects; **NULL while the window is hidden**, so query them again after each show | [H video:1655-1661] |
| Cocoa | `SDL_PROP_WINDOW_COCOA_WINDOW_POINTER` ("SDL.window.cocoa.window") | `NSWindow*` (`__unsafe_unretained`) | [H video:1644] |
| Windows | `SDL_PROP_WINDOW_WIN32_HWND_POINTER` ("SDL.window.win32.hwnd") | `HWND` | [H video:1650] |

The `SDL_SysWMinfo` byte-offset reads (`_SDL_SYSWMINFO_SIZE`, `+5`, `+9`, `+17`) are deleted with the call.

## 4. Counts

Function call sites (284). The kinds are those of §1.

| kind | sites | main names |
|---|---|---|
| U: unchanged | 122 | DestroyTexture/Renderer, SetRenderDrawColor (18), GetError (14), SetRenderTarget, RenderPresent/Clear, window getters and setters, CreateTextureFromSurface, IMG_Load, TTF_OpenFont/CloseFont/SetFontHinting, 3 of 4 TTF_Init |
| R: rename only (constants included) | 87 | RenderSetScale (24), FreeSurface (15), RenderFillRectF (8), RenderGetScale (6), RenderGeometry (4; the vertex struct is counted below), RenderSetClipRect with NULL (4), PeepEvents (3), RenderFlush (3), RenderCopy with NULL (2), TTF renames |
| S: signature or semantic change | 65 | RenderFillRect with SDL_Rect (14), RenderCopy with rects (8), IMG_SavePNG (4), mouse state (4), GetTicks (3), clip-at-scale-1 (3), surface creation and conversion (7), CreateWindow, CreateRenderer (2), CreateTexture blend (2), QueryTexture (2), display bounds (2), bool-tested Init/OpenURL/VSync/TTF_Init, raw bool ccalls (3), text input (2), event filter |
| N: no direct equivalent | 10 | GetWindowWMInfo (2), GetVersion (2), GetNumVideoDisplays (2), GetRendererInfo (2), GetDisplayDPI (1), SetHint(RENDER_SCALE_QUALITY) (1) |

Struct constructor sites (69):
- U: 54 (SDL_Rect 29, SDL_FRect 9, SDL_FPoint 14, SDL_Color for glyphs 2).
- S: 14 (SDL_Vertex 10, SDL_Color in vertices 4).
- N: 1 (SDL_Keysym).

Not counted as call sites, but each needs editing:
- Event field and offset reads: about 45 field reads in `_poll_window_input`, `sdl_to_keypress`, `_take_window_size_events!` and `_drop_focus_event`.
- 10 byte-offset reads in `SdlHeldFrames.jl`.
- 6 hex literals for event types or subtypes.
- 7 window-flag constants and 7 cursor constants.
- `SDL_SysWMinfo` offset code.
- The Cocoa swizzle.

Rough sizing:
- Of the 284 function call sites: 43% need nothing (U), 31% are mechanical renames (R), 23% need a signature or semantic change (S), and 4% have no direct equivalent (N).
- The S and N sites are few, but they sit in the riskiest code.
- The work concentrates in five places:
  - event decoding (B:5735-5884, `SdlHeldFrames.jl`, `SdlWorkload.jl`);
  - the clip × scale scheme (H1);
  - window creation and popups (§3, H10, H13);
  - high-DPI and display probing (H9);
  - offscreen flushes and defaults (H2-H4).
