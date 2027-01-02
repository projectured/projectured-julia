# The lock of the second Julia process, for Linux on x86-64. A filter in the kernel (`man 2 seccomp`) looks at each system call of the
# process, and a process can not take a filter away. So no code of a loop comes around it, also when the loop catches each exception.

"One instruction of a filter, as the kernel has it: its code, two jumps, and a number."
struct FilterStep
    code::UInt16
    jump_if::UInt8
    jump_else::UInt8
    number::UInt32
end

const LOAD_WORD, JUMP_EQUAL, JUMP_ANY_BIT, GIVE_ANSWER = 0x0020, 0x0015, 0x0045, 0x0006
const ALLOW, STOP_PROCESS, READ_ONLY_ERROR, NO_ACCESS_ERROR = 0x7fff0000, 0x80000000, 0x00050000 | UInt32(Libc.EROFS), 0x00050000 | UInt32(Libc.EACCES)
const X86_64 = 0xc000003e

"The numbers of the system calls that write a file, open a connection, start a program or change another process."
const CHANGING_CALLS = [41, 42, 49, 50, 53,                             # socket, connect, bind, listen, socketpair
    59, 322, 62, 101,                                                   # execve, execveat, kill, ptrace
    76, 82, 83, 84, 85, 86, 87, 88, 90, 92, 94, 132, 133, 161, 165,     # truncate, rename, mkdir, rmdir, creat, link, unlink, symlink, chmod, chown, lchown, utime, mknod, chroot, mount
    188, 189, 235, 258, 259, 260, 261, 263, 264, 265, 266, 268, 280, 316, 437, 425, 452]
    # setxattr, lsetxattr, utimes, mkdirat, mknodat, fchownat, futimesat, unlinkat, renameat, linkat, symlinkat, fchmodat, utimensat, renameat2, openat2, io_uring_setup, fchmodat2

"The flags of `open` that change a file: `O_WRONLY`, `O_RDWR`, `O_CREAT` and `O_TRUNC`."
const CHANGING_FLAGS = 0x00000243

"The system calls that evaluated code needs: memory, the threads of the process, and the files that are open already."
const WORKING_CALLS = [0, 1, 17, 18, 19, 20, 3, 5, 8, 77, 319,          # read, write, pread64, pwrite64, readv, writev, close, fstat, lseek, ftruncate, memfd_create
    9, 10, 11, 12, 25, 28, 324,                                         # mmap, mprotect, munmap, brk, mremap, madvise, membarrier
    13, 14, 15, 131, 186, 24, 202, 334, 273, 60, 231,                   # rt_sigaction, rt_sigprocmask, rt_sigreturn, sigaltstack, gettid, sched_yield, futex, rseq, set_robust_list, exit, exit_group
    7, 271, 232, 233, 281, 441, 290, 219, 35, 230, 228, 98]             # poll, ppoll, epoll_wait, epoll_ctl, epoll_pwait, epoll_pwait2, eventfd2, restart_syscall, nanosleep, clock_nanosleep, clock_gettime, getrusage

"Whether this computer has the lock."
has_system_lock() = Sys.islinux() && Sys.ARCH === :x86_64

"The steps that stop the process for a call of another kind of processor, and then load the number of the call."
start_filter() = [FilterStep(LOAD_WORD, 0, 0, 4), FilterStep(JUMP_EQUAL, 1, 0, X86_64), FilterStep(GIVE_ANSWER, 0, 0, STOP_PROCESS), FilterStep(LOAD_WORD, 0, 0, 0)]

"The steps that give the answer `for_write` to an `open` that changes a file, and the answer `for_read` to each other `open`."
function judge_open(for_write::UInt32, for_read::UInt32)
    # The flags of `open` are its second value, and those of `openat` are its third one. A value has 8 bytes, and the first one is at byte 16.
    return reduce(vcat, [FilterStep(JUMP_EQUAL, 0, 4, call), FilterStep(LOAD_WORD, 0, 0, place), FilterStep(JUMP_ANY_BIT, 0, 1, CHANGING_FLAGS),
        FilterStep(GIVE_ANSWER, 0, 0, for_write), FilterStep(GIVE_ANSWER, 0, 0, for_read)] for (call, place) in ((2, 24), (257, 32)))
end

"From now on, a call that changes a file or starts a program gives an error in this process, and so does a connection."
function forbid_writes()
    steps = [start_filter(); judge_open(READ_ONLY_ERROR, ALLOW)]
    foreach(call -> append!(steps, [FilterStep(JUMP_EQUAL, 0, 1, call), FilterStep(GIVE_ANSWER, 0, 0, READ_ONLY_ERROR)]), CHANGING_CALLS)
    return add_filter(push!(steps, FilterStep(GIVE_ANSWER, 0, 0, ALLOW)))
end

"""
From now on, each other call than one of the `WORKING_CALLS` ends the process. A signal can go only to a thread of the process. An `open` for
a read gives an error, because Julia tries to open its own library for each exception.
"""
function allow_only_work()
    steps, tgkill, first_value = [start_filter(); judge_open(STOP_PROCESS, NO_ACCESS_ERROR)], 234, 16
    append!(steps, [FilterStep(JUMP_EQUAL, 0, 4, tgkill), FilterStep(LOAD_WORD, 0, 0, first_value), FilterStep(JUMP_EQUAL, 0, 1, getpid()),
        FilterStep(GIVE_ANSWER, 0, 0, ALLOW), FilterStep(GIVE_ANSWER, 0, 0, STOP_PROCESS)])
    foreach(call -> append!(steps, [FilterStep(JUMP_EQUAL, 0, 1, call), FilterStep(GIVE_ANSWER, 0, 0, ALLOW)]), WORKING_CALLS)
    return add_filter(push!(steps, FilterStep(GIVE_ANSWER, 0, 0, STOP_PROCESS)))
end

"Give the filter to the kernel, for all threads of the process."
function add_filter(steps::Vector{FilterStep})
    set_no_new_privileges, seccomp, set_filter, all_threads = 38, 317, 1, 1
    ccall(:prctl, Cint, (Cint, Culong, Culong, Culong, Culong), set_no_new_privileges, 1, 0, 0, 0) == 0 || Base.systemerror(:prctl)
    GC.@preserve steps begin
        program = Ref((UInt64(length(steps)), UInt64(pointer(steps))))       # the count has 2 bytes, and the address starts at byte 8
        ccall(:syscall, Clong, (Clong, Clong, Clong, Ptr{Cvoid}), seccomp, set_filter, all_threads, program) == 0 || Base.systemerror(:seccomp)
    end
    return nothing
end
