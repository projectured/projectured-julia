# A fragment of Sdl3LibraryModule: the functions, the types and the constants of
# the C API of SDL 3.4.22, SDL3_ttf 3.2.2 and SDL3_image 3.4.8.
# tool/sdl3library/generate.jl writes this file from the headers; do not edit it.

# The function-like macros of the headers that the constants below use.
SDL_UINT64_C(value) = UInt64(value)
SDL_SINT64_C(value) = Int64(value)
SDL_VERSIONNUM(major, minor, patch) = major * 1000000 + minor * 1000 + patch
SDL_BUTTON_MASK(button) = UInt32(1) << (button - 1)
SDL_WINDOWPOS_UNDEFINED_DISPLAY(display) = SDL_WINDOWPOS_UNDEFINED_MASK | display
SDL_WINDOWPOS_CENTERED_DISPLAY(display) = SDL_WINDOWPOS_CENTERED_MASK | display

# The constants that C writes with a cast of a negative number.
const SDL_MIN_SINT8 = typemin(Int8)
const SDL_MIN_SINT16 = typemin(Int16)
const SDL_MIN_SINT32 = typemin(Int32)
const SDL_MAX_SINT64 = typemax(Int64)
const SDL_MIN_SINT64 = typemin(Int64)
const SDL_MAX_TIME = SDL_MAX_SINT64
const SDL_MIN_TIME = SDL_MIN_SINT64
const SDL_TOUCH_MOUSEID = typemax(UInt32)
const SDL_MOUSE_TOUCHID = typemax(UInt64)
const SDL_PEN_MOUSEID = typemax(UInt32) - UInt32(1)
const SDL_PEN_TOUCHID = typemax(UInt64) - UInt64(1)



struct SDL_AssertData
    always_ignore::Bool
    trigger_count::Cuint
    condition::Ptr{Cchar}
    filename::Ptr{Cchar}
    linenum::Cint
    _function::Ptr{Cchar}
    next::Ptr{SDL_AssertData}
end

const SDL_AssertState = UInt32
const SDL_ASSERTION_RETRY = 0 % UInt32
const SDL_ASSERTION_BREAK = 1 % UInt32
const SDL_ASSERTION_ABORT = 2 % UInt32
const SDL_ASSERTION_IGNORE = 3 % UInt32
const SDL_ASSERTION_ALWAYS_IGNORE = 4 % UInt32

function SDL_ReportAssertion(data, func, file, line)
    @ccall libsdl3.SDL_ReportAssertion(data::Ptr{SDL_AssertData}, func::Ptr{Cchar}, file::Ptr{Cchar}, line::Cint)::SDL_AssertState
end

# typedef SDL_AssertState ( SDLCALL * SDL_AssertionHandler ) ( const SDL_AssertData * data , void * userdata )
const SDL_AssertionHandler = Ptr{Cvoid}

function SDL_SetAssertionHandler(handler, userdata)
    @ccall libsdl3.SDL_SetAssertionHandler(handler::SDL_AssertionHandler, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_GetDefaultAssertionHandler()
    @ccall libsdl3.SDL_GetDefaultAssertionHandler()::SDL_AssertionHandler
end

function SDL_GetAssertionHandler(puserdata)
    @ccall libsdl3.SDL_GetAssertionHandler(puserdata::Ptr{Ptr{Cvoid}})::SDL_AssertionHandler
end

function SDL_GetAssertionReport()
    @ccall libsdl3.SDL_GetAssertionReport()::Ptr{SDL_AssertData}
end

function SDL_ResetAssertionReport()
    @ccall libsdl3.SDL_ResetAssertionReport()::Cvoid
end

mutable struct SDL_AsyncIO end

const SDL_AsyncIOTaskType = UInt32
const SDL_ASYNCIO_TASK_READ = 0 % UInt32
const SDL_ASYNCIO_TASK_WRITE = 1 % UInt32
const SDL_ASYNCIO_TASK_CLOSE = 2 % UInt32

const SDL_AsyncIOResult = UInt32
const SDL_ASYNCIO_COMPLETE = 0 % UInt32
const SDL_ASYNCIO_FAILURE = 1 % UInt32
const SDL_ASYNCIO_CANCELED = 2 % UInt32

const Uint64 = UInt64

struct SDL_AsyncIOOutcome
    asyncio::Ptr{SDL_AsyncIO}
    type::SDL_AsyncIOTaskType
    result::SDL_AsyncIOResult
    buffer::Ptr{Cvoid}
    offset::Uint64
    bytes_requested::Uint64
    bytes_transferred::Uint64
    userdata::Ptr{Cvoid}
end

mutable struct SDL_AsyncIOQueue end

function SDL_AsyncIOFromFile(file, mode)
    @ccall libsdl3.SDL_AsyncIOFromFile(file::Ptr{Cchar}, mode::Ptr{Cchar})::Ptr{SDL_AsyncIO}
end

const Sint64 = Int64

function SDL_GetAsyncIOSize(asyncio)
    @ccall libsdl3.SDL_GetAsyncIOSize(asyncio::Ptr{SDL_AsyncIO})::Sint64
end

function SDL_ReadAsyncIO(asyncio, ptr, offset, size, queue, userdata)
    @ccall libsdl3.SDL_ReadAsyncIO(asyncio::Ptr{SDL_AsyncIO}, ptr::Ptr{Cvoid}, offset::Uint64, size::Uint64, queue::Ptr{SDL_AsyncIOQueue}, userdata::Ptr{Cvoid})::Bool
end

function SDL_WriteAsyncIO(asyncio, ptr, offset, size, queue, userdata)
    @ccall libsdl3.SDL_WriteAsyncIO(asyncio::Ptr{SDL_AsyncIO}, ptr::Ptr{Cvoid}, offset::Uint64, size::Uint64, queue::Ptr{SDL_AsyncIOQueue}, userdata::Ptr{Cvoid})::Bool
end

function SDL_CloseAsyncIO(asyncio, flush, queue, userdata)
    @ccall libsdl3.SDL_CloseAsyncIO(asyncio::Ptr{SDL_AsyncIO}, flush::Bool, queue::Ptr{SDL_AsyncIOQueue}, userdata::Ptr{Cvoid})::Bool
end

function SDL_CreateAsyncIOQueue()
    @ccall libsdl3.SDL_CreateAsyncIOQueue()::Ptr{SDL_AsyncIOQueue}
end

function SDL_DestroyAsyncIOQueue(queue)
    @ccall libsdl3.SDL_DestroyAsyncIOQueue(queue::Ptr{SDL_AsyncIOQueue})::Cvoid
end

function SDL_GetAsyncIOResult(queue, outcome)
    @ccall libsdl3.SDL_GetAsyncIOResult(queue::Ptr{SDL_AsyncIOQueue}, outcome::Ptr{SDL_AsyncIOOutcome})::Bool
end

const Sint32 = Int32

function SDL_WaitAsyncIOResult(queue, outcome, timeoutMS)
    @ccall libsdl3.SDL_WaitAsyncIOResult(queue::Ptr{SDL_AsyncIOQueue}, outcome::Ptr{SDL_AsyncIOOutcome}, timeoutMS::Sint32)::Bool
end

function SDL_SignalAsyncIOQueue(queue)
    @ccall libsdl3.SDL_SignalAsyncIOQueue(queue::Ptr{SDL_AsyncIOQueue})::Cvoid
end

function SDL_LoadFileAsync(file, queue, userdata)
    @ccall libsdl3.SDL_LoadFileAsync(file::Ptr{Cchar}, queue::Ptr{SDL_AsyncIOQueue}, userdata::Ptr{Cvoid})::Bool
end

struct SDL_AtomicInt
    value::Cint
end

function SDL_AddAtomicInt(a, v)
    @ccall libsdl3.SDL_AddAtomicInt(a::Ptr{SDL_AtomicInt}, v::Cint)::Cint
end

const SDL_SpinLock = Cint

function SDL_TryLockSpinlock(lock)
    @ccall libsdl3.SDL_TryLockSpinlock(lock::Ptr{SDL_SpinLock})::Bool
end

function SDL_LockSpinlock(lock)
    @ccall libsdl3.SDL_LockSpinlock(lock::Ptr{SDL_SpinLock})::Cvoid
end

function SDL_UnlockSpinlock(lock)
    @ccall libsdl3.SDL_UnlockSpinlock(lock::Ptr{SDL_SpinLock})::Cvoid
end

function SDL_MemoryBarrierReleaseFunction()
    @ccall libsdl3.SDL_MemoryBarrierReleaseFunction()::Cvoid
end

function SDL_MemoryBarrierAcquireFunction()
    @ccall libsdl3.SDL_MemoryBarrierAcquireFunction()::Cvoid
end

function SDL_CompareAndSwapAtomicInt(a, oldval, newval)
    @ccall libsdl3.SDL_CompareAndSwapAtomicInt(a::Ptr{SDL_AtomicInt}, oldval::Cint, newval::Cint)::Bool
end

function SDL_SetAtomicInt(a, v)
    @ccall libsdl3.SDL_SetAtomicInt(a::Ptr{SDL_AtomicInt}, v::Cint)::Cint
end

function SDL_GetAtomicInt(a)
    @ccall libsdl3.SDL_GetAtomicInt(a::Ptr{SDL_AtomicInt})::Cint
end

const Uint32 = UInt32

struct SDL_AtomicU32
    value::Uint32
end

function SDL_CompareAndSwapAtomicU32(a, oldval, newval)
    @ccall libsdl3.SDL_CompareAndSwapAtomicU32(a::Ptr{SDL_AtomicU32}, oldval::Uint32, newval::Uint32)::Bool
end

function SDL_SetAtomicU32(a, v)
    @ccall libsdl3.SDL_SetAtomicU32(a::Ptr{SDL_AtomicU32}, v::Uint32)::Uint32
end

function SDL_GetAtomicU32(a)
    @ccall libsdl3.SDL_GetAtomicU32(a::Ptr{SDL_AtomicU32})::Uint32
end

function SDL_AddAtomicU32(a, v)
    @ccall libsdl3.SDL_AddAtomicU32(a::Ptr{SDL_AtomicU32}, v::Cint)::Uint32
end

function SDL_CompareAndSwapAtomicPointer(a, oldval, newval)
    @ccall libsdl3.SDL_CompareAndSwapAtomicPointer(a::Ptr{Ptr{Cvoid}}, oldval::Ptr{Cvoid}, newval::Ptr{Cvoid})::Bool
end

function SDL_SetAtomicPointer(a, v)
    @ccall libsdl3.SDL_SetAtomicPointer(a::Ptr{Ptr{Cvoid}}, v::Ptr{Cvoid})::Ptr{Cvoid}
end

function SDL_GetAtomicPointer(a)
    @ccall libsdl3.SDL_GetAtomicPointer(a::Ptr{Ptr{Cvoid}})::Ptr{Cvoid}
end

const Uint16 = UInt16

const SDL_AudioDeviceID = Uint32

const SDL_AudioFormat = UInt32
const SDL_AUDIO_UNKNOWN = 0 % UInt32
const SDL_AUDIO_U8 = 8 % UInt32
const SDL_AUDIO_S8 = 32776 % UInt32
const SDL_AUDIO_S16LE = 32784 % UInt32
const SDL_AUDIO_S16BE = 36880 % UInt32
const SDL_AUDIO_S32LE = 32800 % UInt32
const SDL_AUDIO_S32BE = 36896 % UInt32
const SDL_AUDIO_F32LE = 33056 % UInt32
const SDL_AUDIO_F32BE = 37152 % UInt32
const SDL_AUDIO_S16 = 32784 % UInt32
const SDL_AUDIO_S32 = 32800 % UInt32
const SDL_AUDIO_F32 = 33056 % UInt32

struct SDL_AudioSpec
    format::SDL_AudioFormat
    channels::Cint
    freq::Cint
end

mutable struct SDL_AudioStream end

function SDL_GetNumAudioDrivers()
    @ccall libsdl3.SDL_GetNumAudioDrivers()::Cint
end

function SDL_GetAudioDriver(index)
    @ccall libsdl3.SDL_GetAudioDriver(index::Cint)::Ptr{Cchar}
end

function SDL_GetCurrentAudioDriver()
    @ccall libsdl3.SDL_GetCurrentAudioDriver()::Ptr{Cchar}
end

function SDL_GetAudioPlaybackDevices(count)
    @ccall libsdl3.SDL_GetAudioPlaybackDevices(count::Ptr{Cint})::Ptr{SDL_AudioDeviceID}
end

function SDL_GetAudioRecordingDevices(count)
    @ccall libsdl3.SDL_GetAudioRecordingDevices(count::Ptr{Cint})::Ptr{SDL_AudioDeviceID}
end

function SDL_GetAudioDeviceName(devid)
    @ccall libsdl3.SDL_GetAudioDeviceName(devid::SDL_AudioDeviceID)::Ptr{Cchar}
end

function SDL_GetAudioDeviceFormat(devid, spec, sample_frames)
    @ccall libsdl3.SDL_GetAudioDeviceFormat(devid::SDL_AudioDeviceID, spec::Ptr{SDL_AudioSpec}, sample_frames::Ptr{Cint})::Bool
end

function SDL_GetAudioDeviceChannelMap(devid, count)
    @ccall libsdl3.SDL_GetAudioDeviceChannelMap(devid::SDL_AudioDeviceID, count::Ptr{Cint})::Ptr{Cint}
end

function SDL_OpenAudioDevice(devid, spec)
    @ccall libsdl3.SDL_OpenAudioDevice(devid::SDL_AudioDeviceID, spec::Ptr{SDL_AudioSpec})::SDL_AudioDeviceID
end

function SDL_IsAudioDevicePhysical(devid)
    @ccall libsdl3.SDL_IsAudioDevicePhysical(devid::SDL_AudioDeviceID)::Bool
end

function SDL_IsAudioDevicePlayback(devid)
    @ccall libsdl3.SDL_IsAudioDevicePlayback(devid::SDL_AudioDeviceID)::Bool
end

function SDL_PauseAudioDevice(devid)
    @ccall libsdl3.SDL_PauseAudioDevice(devid::SDL_AudioDeviceID)::Bool
end

function SDL_ResumeAudioDevice(devid)
    @ccall libsdl3.SDL_ResumeAudioDevice(devid::SDL_AudioDeviceID)::Bool
end

function SDL_AudioDevicePaused(devid)
    @ccall libsdl3.SDL_AudioDevicePaused(devid::SDL_AudioDeviceID)::Bool
end

function SDL_GetAudioDeviceGain(devid)
    @ccall libsdl3.SDL_GetAudioDeviceGain(devid::SDL_AudioDeviceID)::Cfloat
end

function SDL_SetAudioDeviceGain(devid, gain)
    @ccall libsdl3.SDL_SetAudioDeviceGain(devid::SDL_AudioDeviceID, gain::Cfloat)::Bool
end

function SDL_CloseAudioDevice(devid)
    @ccall libsdl3.SDL_CloseAudioDevice(devid::SDL_AudioDeviceID)::Cvoid
end

function SDL_BindAudioStreams(devid, streams, num_streams)
    @ccall libsdl3.SDL_BindAudioStreams(devid::SDL_AudioDeviceID, streams::Ptr{Ptr{SDL_AudioStream}}, num_streams::Cint)::Bool
end

function SDL_BindAudioStream(devid, stream)
    @ccall libsdl3.SDL_BindAudioStream(devid::SDL_AudioDeviceID, stream::Ptr{SDL_AudioStream})::Bool
end

function SDL_UnbindAudioStreams(streams, num_streams)
    @ccall libsdl3.SDL_UnbindAudioStreams(streams::Ptr{Ptr{SDL_AudioStream}}, num_streams::Cint)::Cvoid
end

function SDL_UnbindAudioStream(stream)
    @ccall libsdl3.SDL_UnbindAudioStream(stream::Ptr{SDL_AudioStream})::Cvoid
end

function SDL_GetAudioStreamDevice(stream)
    @ccall libsdl3.SDL_GetAudioStreamDevice(stream::Ptr{SDL_AudioStream})::SDL_AudioDeviceID
end

function SDL_CreateAudioStream(src_spec, dst_spec)
    @ccall libsdl3.SDL_CreateAudioStream(src_spec::Ptr{SDL_AudioSpec}, dst_spec::Ptr{SDL_AudioSpec})::Ptr{SDL_AudioStream}
end

const SDL_PropertiesID = Uint32

function SDL_GetAudioStreamProperties(stream)
    @ccall libsdl3.SDL_GetAudioStreamProperties(stream::Ptr{SDL_AudioStream})::SDL_PropertiesID
end

function SDL_GetAudioStreamFormat(stream, src_spec, dst_spec)
    @ccall libsdl3.SDL_GetAudioStreamFormat(stream::Ptr{SDL_AudioStream}, src_spec::Ptr{SDL_AudioSpec}, dst_spec::Ptr{SDL_AudioSpec})::Bool
end

function SDL_SetAudioStreamFormat(stream, src_spec, dst_spec)
    @ccall libsdl3.SDL_SetAudioStreamFormat(stream::Ptr{SDL_AudioStream}, src_spec::Ptr{SDL_AudioSpec}, dst_spec::Ptr{SDL_AudioSpec})::Bool
end

function SDL_GetAudioStreamFrequencyRatio(stream)
    @ccall libsdl3.SDL_GetAudioStreamFrequencyRatio(stream::Ptr{SDL_AudioStream})::Cfloat
end

function SDL_SetAudioStreamFrequencyRatio(stream, ratio)
    @ccall libsdl3.SDL_SetAudioStreamFrequencyRatio(stream::Ptr{SDL_AudioStream}, ratio::Cfloat)::Bool
end

function SDL_GetAudioStreamGain(stream)
    @ccall libsdl3.SDL_GetAudioStreamGain(stream::Ptr{SDL_AudioStream})::Cfloat
end

function SDL_SetAudioStreamGain(stream, gain)
    @ccall libsdl3.SDL_SetAudioStreamGain(stream::Ptr{SDL_AudioStream}, gain::Cfloat)::Bool
end

function SDL_GetAudioStreamInputChannelMap(stream, count)
    @ccall libsdl3.SDL_GetAudioStreamInputChannelMap(stream::Ptr{SDL_AudioStream}, count::Ptr{Cint})::Ptr{Cint}
end

function SDL_GetAudioStreamOutputChannelMap(stream, count)
    @ccall libsdl3.SDL_GetAudioStreamOutputChannelMap(stream::Ptr{SDL_AudioStream}, count::Ptr{Cint})::Ptr{Cint}
end

function SDL_SetAudioStreamInputChannelMap(stream, chmap, count)
    @ccall libsdl3.SDL_SetAudioStreamInputChannelMap(stream::Ptr{SDL_AudioStream}, chmap::Ptr{Cint}, count::Cint)::Bool
end

function SDL_SetAudioStreamOutputChannelMap(stream, chmap, count)
    @ccall libsdl3.SDL_SetAudioStreamOutputChannelMap(stream::Ptr{SDL_AudioStream}, chmap::Ptr{Cint}, count::Cint)::Bool
end

function SDL_PutAudioStreamData(stream, buf, len)
    @ccall libsdl3.SDL_PutAudioStreamData(stream::Ptr{SDL_AudioStream}, buf::Ptr{Cvoid}, len::Cint)::Bool
end

# typedef void ( SDLCALL * SDL_AudioStreamDataCompleteCallback ) ( void * userdata , const void * buf , int buflen )
const SDL_AudioStreamDataCompleteCallback = Ptr{Cvoid}

function SDL_PutAudioStreamDataNoCopy(stream, buf, len, callback, userdata)
    @ccall libsdl3.SDL_PutAudioStreamDataNoCopy(stream::Ptr{SDL_AudioStream}, buf::Ptr{Cvoid}, len::Cint, callback::SDL_AudioStreamDataCompleteCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_PutAudioStreamPlanarData(stream, channel_buffers, num_channels, num_samples)
    @ccall libsdl3.SDL_PutAudioStreamPlanarData(stream::Ptr{SDL_AudioStream}, channel_buffers::Ptr{Ptr{Cvoid}}, num_channels::Cint, num_samples::Cint)::Bool
end

function SDL_GetAudioStreamData(stream, buf, len)
    @ccall libsdl3.SDL_GetAudioStreamData(stream::Ptr{SDL_AudioStream}, buf::Ptr{Cvoid}, len::Cint)::Cint
end

function SDL_GetAudioStreamAvailable(stream)
    @ccall libsdl3.SDL_GetAudioStreamAvailable(stream::Ptr{SDL_AudioStream})::Cint
end

function SDL_GetAudioStreamQueued(stream)
    @ccall libsdl3.SDL_GetAudioStreamQueued(stream::Ptr{SDL_AudioStream})::Cint
end

function SDL_FlushAudioStream(stream)
    @ccall libsdl3.SDL_FlushAudioStream(stream::Ptr{SDL_AudioStream})::Bool
end

function SDL_ClearAudioStream(stream)
    @ccall libsdl3.SDL_ClearAudioStream(stream::Ptr{SDL_AudioStream})::Bool
end

function SDL_PauseAudioStreamDevice(stream)
    @ccall libsdl3.SDL_PauseAudioStreamDevice(stream::Ptr{SDL_AudioStream})::Bool
end

function SDL_ResumeAudioStreamDevice(stream)
    @ccall libsdl3.SDL_ResumeAudioStreamDevice(stream::Ptr{SDL_AudioStream})::Bool
end

function SDL_AudioStreamDevicePaused(stream)
    @ccall libsdl3.SDL_AudioStreamDevicePaused(stream::Ptr{SDL_AudioStream})::Bool
end

function SDL_LockAudioStream(stream)
    @ccall libsdl3.SDL_LockAudioStream(stream::Ptr{SDL_AudioStream})::Bool
end

function SDL_UnlockAudioStream(stream)
    @ccall libsdl3.SDL_UnlockAudioStream(stream::Ptr{SDL_AudioStream})::Bool
end

# typedef void ( SDLCALL * SDL_AudioStreamCallback ) ( void * userdata , SDL_AudioStream * stream , int additional_amount , int total_amount )
const SDL_AudioStreamCallback = Ptr{Cvoid}

function SDL_SetAudioStreamGetCallback(stream, callback, userdata)
    @ccall libsdl3.SDL_SetAudioStreamGetCallback(stream::Ptr{SDL_AudioStream}, callback::SDL_AudioStreamCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_SetAudioStreamPutCallback(stream, callback, userdata)
    @ccall libsdl3.SDL_SetAudioStreamPutCallback(stream::Ptr{SDL_AudioStream}, callback::SDL_AudioStreamCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_DestroyAudioStream(stream)
    @ccall libsdl3.SDL_DestroyAudioStream(stream::Ptr{SDL_AudioStream})::Cvoid
end

function SDL_OpenAudioDeviceStream(devid, spec, callback, userdata)
    @ccall libsdl3.SDL_OpenAudioDeviceStream(devid::SDL_AudioDeviceID, spec::Ptr{SDL_AudioSpec}, callback::SDL_AudioStreamCallback, userdata::Ptr{Cvoid})::Ptr{SDL_AudioStream}
end

# typedef void ( SDLCALL * SDL_AudioPostmixCallback ) ( void * userdata , const SDL_AudioSpec * spec , float * buffer , int buflen )
const SDL_AudioPostmixCallback = Ptr{Cvoid}

function SDL_SetAudioPostmixCallback(devid, callback, userdata)
    @ccall libsdl3.SDL_SetAudioPostmixCallback(devid::SDL_AudioDeviceID, callback::SDL_AudioPostmixCallback, userdata::Ptr{Cvoid})::Bool
end

mutable struct SDL_IOStream end

const Uint8 = UInt8

function SDL_LoadWAV_IO(src, closeio, spec, audio_buf, audio_len)
    @ccall libsdl3.SDL_LoadWAV_IO(src::Ptr{SDL_IOStream}, closeio::Bool, spec::Ptr{SDL_AudioSpec}, audio_buf::Ptr{Ptr{Uint8}}, audio_len::Ptr{Uint32})::Bool
end

function SDL_LoadWAV(path, spec, audio_buf, audio_len)
    @ccall libsdl3.SDL_LoadWAV(path::Ptr{Cchar}, spec::Ptr{SDL_AudioSpec}, audio_buf::Ptr{Ptr{Uint8}}, audio_len::Ptr{Uint32})::Bool
end

function SDL_MixAudio(dst, src, format, len, volume)
    @ccall libsdl3.SDL_MixAudio(dst::Ptr{Uint8}, src::Ptr{Uint8}, format::SDL_AudioFormat, len::Uint32, volume::Cfloat)::Bool
end

function SDL_ConvertAudioSamples(src_spec, src_data, src_len, dst_spec, dst_data, dst_len)
    @ccall libsdl3.SDL_ConvertAudioSamples(src_spec::Ptr{SDL_AudioSpec}, src_data::Ptr{Uint8}, src_len::Cint, dst_spec::Ptr{SDL_AudioSpec}, dst_data::Ptr{Ptr{Uint8}}, dst_len::Ptr{Cint})::Bool
end

function SDL_GetAudioFormatName(format)
    @ccall libsdl3.SDL_GetAudioFormatName(format::SDL_AudioFormat)::Ptr{Cchar}
end

function SDL_GetSilenceValueForFormat(format)
    @ccall libsdl3.SDL_GetSilenceValueForFormat(format::SDL_AudioFormat)::Cint
end

function SDL_MostSignificantBitIndex32(x)
    @ccall libsdl3.SDL_MostSignificantBitIndex32(x::Uint32)::Cint
end

function SDL_HasExactlyOneBitSet32(x)
    @ccall libsdl3.SDL_HasExactlyOneBitSet32(x::Uint32)::Bool
end

const SDL_BlendMode = Uint32

const SDL_BlendOperation = UInt32
const SDL_BLENDOPERATION_ADD = 1 % UInt32
const SDL_BLENDOPERATION_SUBTRACT = 2 % UInt32
const SDL_BLENDOPERATION_REV_SUBTRACT = 3 % UInt32
const SDL_BLENDOPERATION_MINIMUM = 4 % UInt32
const SDL_BLENDOPERATION_MAXIMUM = 5 % UInt32

const SDL_BlendFactor = UInt32
const SDL_BLENDFACTOR_ZERO = 1 % UInt32
const SDL_BLENDFACTOR_ONE = 2 % UInt32
const SDL_BLENDFACTOR_SRC_COLOR = 3 % UInt32
const SDL_BLENDFACTOR_ONE_MINUS_SRC_COLOR = 4 % UInt32
const SDL_BLENDFACTOR_SRC_ALPHA = 5 % UInt32
const SDL_BLENDFACTOR_ONE_MINUS_SRC_ALPHA = 6 % UInt32
const SDL_BLENDFACTOR_DST_COLOR = 7 % UInt32
const SDL_BLENDFACTOR_ONE_MINUS_DST_COLOR = 8 % UInt32
const SDL_BLENDFACTOR_DST_ALPHA = 9 % UInt32
const SDL_BLENDFACTOR_ONE_MINUS_DST_ALPHA = 10 % UInt32

function SDL_ComposeCustomBlendMode(srcColorFactor, dstColorFactor, colorOperation, srcAlphaFactor, dstAlphaFactor, alphaOperation)
    @ccall libsdl3.SDL_ComposeCustomBlendMode(srcColorFactor::SDL_BlendFactor, dstColorFactor::SDL_BlendFactor, colorOperation::SDL_BlendOperation, srcAlphaFactor::SDL_BlendFactor, dstAlphaFactor::SDL_BlendFactor, alphaOperation::SDL_BlendOperation)::SDL_BlendMode
end

const SDL_CameraID = Uint32

mutable struct SDL_Camera end

const SDL_PixelFormat = UInt32
const SDL_PIXELFORMAT_UNKNOWN = 0 % UInt32
const SDL_PIXELFORMAT_INDEX1LSB = 286261504 % UInt32
const SDL_PIXELFORMAT_INDEX1MSB = 287310080 % UInt32
const SDL_PIXELFORMAT_INDEX2LSB = 470811136 % UInt32
const SDL_PIXELFORMAT_INDEX2MSB = 471859712 % UInt32
const SDL_PIXELFORMAT_INDEX4LSB = 303039488 % UInt32
const SDL_PIXELFORMAT_INDEX4MSB = 304088064 % UInt32
const SDL_PIXELFORMAT_INDEX8 = 318769153 % UInt32
const SDL_PIXELFORMAT_RGB332 = 336660481 % UInt32
const SDL_PIXELFORMAT_XRGB4444 = 353504258 % UInt32
const SDL_PIXELFORMAT_XBGR4444 = 357698562 % UInt32
const SDL_PIXELFORMAT_XRGB1555 = 353570562 % UInt32
const SDL_PIXELFORMAT_XBGR1555 = 357764866 % UInt32
const SDL_PIXELFORMAT_ARGB4444 = 355602434 % UInt32
const SDL_PIXELFORMAT_RGBA4444 = 356651010 % UInt32
const SDL_PIXELFORMAT_ABGR4444 = 359796738 % UInt32
const SDL_PIXELFORMAT_BGRA4444 = 360845314 % UInt32
const SDL_PIXELFORMAT_ARGB1555 = 355667970 % UInt32
const SDL_PIXELFORMAT_RGBA5551 = 356782082 % UInt32
const SDL_PIXELFORMAT_ABGR1555 = 359862274 % UInt32
const SDL_PIXELFORMAT_BGRA5551 = 360976386 % UInt32
const SDL_PIXELFORMAT_RGB565 = 353701890 % UInt32
const SDL_PIXELFORMAT_BGR565 = 357896194 % UInt32
const SDL_PIXELFORMAT_RGB24 = 386930691 % UInt32
const SDL_PIXELFORMAT_BGR24 = 390076419 % UInt32
const SDL_PIXELFORMAT_XRGB8888 = 370546692 % UInt32
const SDL_PIXELFORMAT_RGBX8888 = 371595268 % UInt32
const SDL_PIXELFORMAT_XBGR8888 = 374740996 % UInt32
const SDL_PIXELFORMAT_BGRX8888 = 375789572 % UInt32
const SDL_PIXELFORMAT_ARGB8888 = 372645892 % UInt32
const SDL_PIXELFORMAT_RGBA8888 = 373694468 % UInt32
const SDL_PIXELFORMAT_ABGR8888 = 376840196 % UInt32
const SDL_PIXELFORMAT_BGRA8888 = 377888772 % UInt32
const SDL_PIXELFORMAT_XRGB2101010 = 370614276 % UInt32
const SDL_PIXELFORMAT_XBGR2101010 = 374808580 % UInt32
const SDL_PIXELFORMAT_ARGB2101010 = 372711428 % UInt32
const SDL_PIXELFORMAT_ABGR2101010 = 376905732 % UInt32
const SDL_PIXELFORMAT_RGB48 = 403714054 % UInt32
const SDL_PIXELFORMAT_BGR48 = 406859782 % UInt32
const SDL_PIXELFORMAT_RGBA64 = 404766728 % UInt32
const SDL_PIXELFORMAT_ARGB64 = 405815304 % UInt32
const SDL_PIXELFORMAT_BGRA64 = 407912456 % UInt32
const SDL_PIXELFORMAT_ABGR64 = 408961032 % UInt32
const SDL_PIXELFORMAT_RGB48_FLOAT = 437268486 % UInt32
const SDL_PIXELFORMAT_BGR48_FLOAT = 440414214 % UInt32
const SDL_PIXELFORMAT_RGBA64_FLOAT = 438321160 % UInt32
const SDL_PIXELFORMAT_ARGB64_FLOAT = 439369736 % UInt32
const SDL_PIXELFORMAT_BGRA64_FLOAT = 441466888 % UInt32
const SDL_PIXELFORMAT_ABGR64_FLOAT = 442515464 % UInt32
const SDL_PIXELFORMAT_RGB96_FLOAT = 454057996 % UInt32
const SDL_PIXELFORMAT_BGR96_FLOAT = 457203724 % UInt32
const SDL_PIXELFORMAT_RGBA128_FLOAT = 455114768 % UInt32
const SDL_PIXELFORMAT_ARGB128_FLOAT = 456163344 % UInt32
const SDL_PIXELFORMAT_BGRA128_FLOAT = 458260496 % UInt32
const SDL_PIXELFORMAT_ABGR128_FLOAT = 459309072 % UInt32
const SDL_PIXELFORMAT_YV12 = 842094169 % UInt32
const SDL_PIXELFORMAT_IYUV = 1448433993 % UInt32
const SDL_PIXELFORMAT_YUY2 = 844715353 % UInt32
const SDL_PIXELFORMAT_UYVY = 1498831189 % UInt32
const SDL_PIXELFORMAT_YVYU = 1431918169 % UInt32
const SDL_PIXELFORMAT_NV12 = 842094158 % UInt32
const SDL_PIXELFORMAT_NV21 = 825382478 % UInt32
const SDL_PIXELFORMAT_P010 = 808530000 % UInt32
const SDL_PIXELFORMAT_EXTERNAL_OES = 542328143 % UInt32
const SDL_PIXELFORMAT_MJPG = 1196444237 % UInt32
const SDL_PIXELFORMAT_RGBA32 = 376840196 % UInt32
const SDL_PIXELFORMAT_ARGB32 = 377888772 % UInt32
const SDL_PIXELFORMAT_BGRA32 = 372645892 % UInt32
const SDL_PIXELFORMAT_ABGR32 = 373694468 % UInt32
const SDL_PIXELFORMAT_RGBX32 = 374740996 % UInt32
const SDL_PIXELFORMAT_XRGB32 = 375789572 % UInt32
const SDL_PIXELFORMAT_BGRX32 = 370546692 % UInt32
const SDL_PIXELFORMAT_XBGR32 = 371595268 % UInt32

const SDL_Colorspace = UInt32
const SDL_COLORSPACE_UNKNOWN = 0 % UInt32
const SDL_COLORSPACE_SRGB = 301991328 % UInt32
const SDL_COLORSPACE_SRGB_LINEAR = 301991168 % UInt32
const SDL_COLORSPACE_HDR10 = 301999616 % UInt32
const SDL_COLORSPACE_JPEG = 570426566 % UInt32
const SDL_COLORSPACE_BT601_LIMITED = 554703046 % UInt32
const SDL_COLORSPACE_BT601_FULL = 571480262 % UInt32
const SDL_COLORSPACE_BT709_LIMITED = 554697761 % UInt32
const SDL_COLORSPACE_BT709_FULL = 571474977 % UInt32
const SDL_COLORSPACE_BT2020_LIMITED = 554706441 % UInt32
const SDL_COLORSPACE_BT2020_FULL = 571483657 % UInt32
const SDL_COLORSPACE_RGB_DEFAULT = 301991328 % UInt32
const SDL_COLORSPACE_YUV_DEFAULT = 554703046 % UInt32

struct SDL_CameraSpec
    format::SDL_PixelFormat
    colorspace::SDL_Colorspace
    width::Cint
    height::Cint
    framerate_numerator::Cint
    framerate_denominator::Cint
end

const SDL_CameraPosition = UInt32
const SDL_CAMERA_POSITION_UNKNOWN = 0 % UInt32
const SDL_CAMERA_POSITION_FRONT_FACING = 1 % UInt32
const SDL_CAMERA_POSITION_BACK_FACING = 2 % UInt32

const SDL_CameraPermissionState = Int32
const SDL_CAMERA_PERMISSION_STATE_DENIED = -1 % Int32
const SDL_CAMERA_PERMISSION_STATE_PENDING = 0 % Int32
const SDL_CAMERA_PERMISSION_STATE_APPROVED = 1 % Int32

function SDL_GetNumCameraDrivers()
    @ccall libsdl3.SDL_GetNumCameraDrivers()::Cint
end

function SDL_GetCameraDriver(index)
    @ccall libsdl3.SDL_GetCameraDriver(index::Cint)::Ptr{Cchar}
end

function SDL_GetCurrentCameraDriver()
    @ccall libsdl3.SDL_GetCurrentCameraDriver()::Ptr{Cchar}
end

function SDL_GetCameras(count)
    @ccall libsdl3.SDL_GetCameras(count::Ptr{Cint})::Ptr{SDL_CameraID}
end

function SDL_GetCameraSupportedFormats(instance_id, count)
    @ccall libsdl3.SDL_GetCameraSupportedFormats(instance_id::SDL_CameraID, count::Ptr{Cint})::Ptr{Ptr{SDL_CameraSpec}}
end

function SDL_GetCameraName(instance_id)
    @ccall libsdl3.SDL_GetCameraName(instance_id::SDL_CameraID)::Ptr{Cchar}
end

function SDL_GetCameraPosition(instance_id)
    @ccall libsdl3.SDL_GetCameraPosition(instance_id::SDL_CameraID)::SDL_CameraPosition
end

function SDL_OpenCamera(instance_id, spec)
    @ccall libsdl3.SDL_OpenCamera(instance_id::SDL_CameraID, spec::Ptr{SDL_CameraSpec})::Ptr{SDL_Camera}
end

function SDL_GetCameraPermissionState(camera)
    @ccall libsdl3.SDL_GetCameraPermissionState(camera::Ptr{SDL_Camera})::SDL_CameraPermissionState
end

function SDL_GetCameraID(camera)
    @ccall libsdl3.SDL_GetCameraID(camera::Ptr{SDL_Camera})::SDL_CameraID
end

function SDL_GetCameraProperties(camera)
    @ccall libsdl3.SDL_GetCameraProperties(camera::Ptr{SDL_Camera})::SDL_PropertiesID
end

function SDL_GetCameraFormat(camera, spec)
    @ccall libsdl3.SDL_GetCameraFormat(camera::Ptr{SDL_Camera}, spec::Ptr{SDL_CameraSpec})::Bool
end

const SDL_SurfaceFlags = Uint32

struct SDL_Surface
    flags::SDL_SurfaceFlags
    format::SDL_PixelFormat
    w::Cint
    h::Cint
    pitch::Cint
    pixels::Ptr{Cvoid}
    refcount::Cint
    reserved::Ptr{Cvoid}
end

function SDL_AcquireCameraFrame(camera, timestampNS)
    @ccall libsdl3.SDL_AcquireCameraFrame(camera::Ptr{SDL_Camera}, timestampNS::Ptr{Uint64})::Ptr{SDL_Surface}
end

function SDL_ReleaseCameraFrame(camera, frame)
    @ccall libsdl3.SDL_ReleaseCameraFrame(camera::Ptr{SDL_Camera}, frame::Ptr{SDL_Surface})::Cvoid
end

function SDL_CloseCamera(camera)
    @ccall libsdl3.SDL_CloseCamera(camera::Ptr{SDL_Camera})::Cvoid
end

function SDL_SetClipboardText(text)
    @ccall libsdl3.SDL_SetClipboardText(text::Ptr{Cchar})::Bool
end

function SDL_GetClipboardText()
    @ccall libsdl3.SDL_GetClipboardText()::Ptr{Cchar}
end

function SDL_HasClipboardText()
    @ccall libsdl3.SDL_HasClipboardText()::Bool
end

function SDL_SetPrimarySelectionText(text)
    @ccall libsdl3.SDL_SetPrimarySelectionText(text::Ptr{Cchar})::Bool
end

function SDL_GetPrimarySelectionText()
    @ccall libsdl3.SDL_GetPrimarySelectionText()::Ptr{Cchar}
end

function SDL_HasPrimarySelectionText()
    @ccall libsdl3.SDL_HasPrimarySelectionText()::Bool
end

# typedef const void * ( SDLCALL * SDL_ClipboardDataCallback ) ( void * userdata , const char * mime_type , size_t * size )
const SDL_ClipboardDataCallback = Ptr{Cvoid}

# typedef void ( SDLCALL * SDL_ClipboardCleanupCallback ) ( void * userdata )
const SDL_ClipboardCleanupCallback = Ptr{Cvoid}

function SDL_SetClipboardData(callback, cleanup, userdata, mime_types, num_mime_types)
    @ccall libsdl3.SDL_SetClipboardData(callback::SDL_ClipboardDataCallback, cleanup::SDL_ClipboardCleanupCallback, userdata::Ptr{Cvoid}, mime_types::Ptr{Ptr{Cchar}}, num_mime_types::Csize_t)::Bool
end

function SDL_ClearClipboardData()
    @ccall libsdl3.SDL_ClearClipboardData()::Bool
end

function SDL_GetClipboardData(mime_type, size)
    @ccall libsdl3.SDL_GetClipboardData(mime_type::Ptr{Cchar}, size::Ptr{Csize_t})::Ptr{Cvoid}
end

function SDL_HasClipboardData(mime_type)
    @ccall libsdl3.SDL_HasClipboardData(mime_type::Ptr{Cchar})::Bool
end

function SDL_GetClipboardMimeTypes(num_mime_types)
    @ccall libsdl3.SDL_GetClipboardMimeTypes(num_mime_types::Ptr{Csize_t})::Ptr{Ptr{Cchar}}
end

function SDL_GetNumLogicalCPUCores()
    @ccall libsdl3.SDL_GetNumLogicalCPUCores()::Cint
end

function SDL_GetCPUCacheLineSize()
    @ccall libsdl3.SDL_GetCPUCacheLineSize()::Cint
end

function SDL_HasAltiVec()
    @ccall libsdl3.SDL_HasAltiVec()::Bool
end

function SDL_HasMMX()
    @ccall libsdl3.SDL_HasMMX()::Bool
end

function SDL_HasSSE()
    @ccall libsdl3.SDL_HasSSE()::Bool
end

function SDL_HasSSE2()
    @ccall libsdl3.SDL_HasSSE2()::Bool
end

function SDL_HasSSE3()
    @ccall libsdl3.SDL_HasSSE3()::Bool
end

function SDL_HasSSE41()
    @ccall libsdl3.SDL_HasSSE41()::Bool
end

function SDL_HasSSE42()
    @ccall libsdl3.SDL_HasSSE42()::Bool
end

function SDL_HasAVX()
    @ccall libsdl3.SDL_HasAVX()::Bool
end

function SDL_HasAVX2()
    @ccall libsdl3.SDL_HasAVX2()::Bool
end

function SDL_HasAVX512F()
    @ccall libsdl3.SDL_HasAVX512F()::Bool
end

function SDL_HasARMSIMD()
    @ccall libsdl3.SDL_HasARMSIMD()::Bool
end

function SDL_HasNEON()
    @ccall libsdl3.SDL_HasNEON()::Bool
end

function SDL_HasLSX()
    @ccall libsdl3.SDL_HasLSX()::Bool
end

function SDL_HasLASX()
    @ccall libsdl3.SDL_HasLASX()::Bool
end

function SDL_GetSystemRAM()
    @ccall libsdl3.SDL_GetSystemRAM()::Cint
end

function SDL_GetSIMDAlignment()
    @ccall libsdl3.SDL_GetSIMDAlignment()::Csize_t
end

function SDL_GetSystemPageSize()
    @ccall libsdl3.SDL_GetSystemPageSize()::Cint
end

struct SDL_DialogFileFilter
    name::Ptr{Cchar}
    pattern::Ptr{Cchar}
end

# typedef void ( SDLCALL * SDL_DialogFileCallback ) ( void * userdata , const char * const * filelist , int filter )
const SDL_DialogFileCallback = Ptr{Cvoid}

mutable struct SDL_Window end

function SDL_ShowOpenFileDialog(callback, userdata, window, filters, nfilters, default_location, allow_many)
    @ccall libsdl3.SDL_ShowOpenFileDialog(callback::SDL_DialogFileCallback, userdata::Ptr{Cvoid}, window::Ptr{SDL_Window}, filters::Ptr{SDL_DialogFileFilter}, nfilters::Cint, default_location::Ptr{Cchar}, allow_many::Bool)::Cvoid
end

function SDL_ShowSaveFileDialog(callback, userdata, window, filters, nfilters, default_location)
    @ccall libsdl3.SDL_ShowSaveFileDialog(callback::SDL_DialogFileCallback, userdata::Ptr{Cvoid}, window::Ptr{SDL_Window}, filters::Ptr{SDL_DialogFileFilter}, nfilters::Cint, default_location::Ptr{Cchar})::Cvoid
end

function SDL_ShowOpenFolderDialog(callback, userdata, window, default_location, allow_many)
    @ccall libsdl3.SDL_ShowOpenFolderDialog(callback::SDL_DialogFileCallback, userdata::Ptr{Cvoid}, window::Ptr{SDL_Window}, default_location::Ptr{Cchar}, allow_many::Bool)::Cvoid
end

const SDL_FileDialogType = UInt32
const SDL_FILEDIALOG_OPENFILE = 0 % UInt32
const SDL_FILEDIALOG_SAVEFILE = 1 % UInt32
const SDL_FILEDIALOG_OPENFOLDER = 2 % UInt32

function SDL_ShowFileDialogWithProperties(type, callback, userdata, props)
    @ccall libsdl3.SDL_ShowFileDialogWithProperties(type::SDL_FileDialogType, callback::SDL_DialogFileCallback, userdata::Ptr{Cvoid}, props::SDL_PropertiesID)::Cvoid
end

function SDL_SwapFloat(x)
    @ccall libsdl3.SDL_SwapFloat(x::Cfloat)::Cfloat
end

function SDL_OutOfMemory()
    @ccall libsdl3.SDL_OutOfMemory()::Bool
end

function SDL_GetError()
    @ccall libsdl3.SDL_GetError()::Ptr{Cchar}
end

function SDL_ClearError()
    @ccall libsdl3.SDL_ClearError()::Bool
end

const SDL_EventType = UInt32
const SDL_EVENT_FIRST = 0 % UInt32
const SDL_EVENT_QUIT = 256 % UInt32
const SDL_EVENT_TERMINATING = 257 % UInt32
const SDL_EVENT_LOW_MEMORY = 258 % UInt32
const SDL_EVENT_WILL_ENTER_BACKGROUND = 259 % UInt32
const SDL_EVENT_DID_ENTER_BACKGROUND = 260 % UInt32
const SDL_EVENT_WILL_ENTER_FOREGROUND = 261 % UInt32
const SDL_EVENT_DID_ENTER_FOREGROUND = 262 % UInt32
const SDL_EVENT_LOCALE_CHANGED = 263 % UInt32
const SDL_EVENT_SYSTEM_THEME_CHANGED = 264 % UInt32
const SDL_EVENT_DISPLAY_ORIENTATION = 337 % UInt32
const SDL_EVENT_DISPLAY_ADDED = 338 % UInt32
const SDL_EVENT_DISPLAY_REMOVED = 339 % UInt32
const SDL_EVENT_DISPLAY_MOVED = 340 % UInt32
const SDL_EVENT_DISPLAY_DESKTOP_MODE_CHANGED = 341 % UInt32
const SDL_EVENT_DISPLAY_CURRENT_MODE_CHANGED = 342 % UInt32
const SDL_EVENT_DISPLAY_CONTENT_SCALE_CHANGED = 343 % UInt32
const SDL_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED = 344 % UInt32
const SDL_EVENT_DISPLAY_FIRST = 337 % UInt32
const SDL_EVENT_DISPLAY_LAST = 344 % UInt32
const SDL_EVENT_WINDOW_SHOWN = 514 % UInt32
const SDL_EVENT_WINDOW_HIDDEN = 515 % UInt32
const SDL_EVENT_WINDOW_EXPOSED = 516 % UInt32
const SDL_EVENT_WINDOW_MOVED = 517 % UInt32
const SDL_EVENT_WINDOW_RESIZED = 518 % UInt32
const SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED = 519 % UInt32
const SDL_EVENT_WINDOW_METAL_VIEW_RESIZED = 520 % UInt32
const SDL_EVENT_WINDOW_MINIMIZED = 521 % UInt32
const SDL_EVENT_WINDOW_MAXIMIZED = 522 % UInt32
const SDL_EVENT_WINDOW_RESTORED = 523 % UInt32
const SDL_EVENT_WINDOW_MOUSE_ENTER = 524 % UInt32
const SDL_EVENT_WINDOW_MOUSE_LEAVE = 525 % UInt32
const SDL_EVENT_WINDOW_FOCUS_GAINED = 526 % UInt32
const SDL_EVENT_WINDOW_FOCUS_LOST = 527 % UInt32
const SDL_EVENT_WINDOW_CLOSE_REQUESTED = 528 % UInt32
const SDL_EVENT_WINDOW_HIT_TEST = 529 % UInt32
const SDL_EVENT_WINDOW_ICCPROF_CHANGED = 530 % UInt32
const SDL_EVENT_WINDOW_DISPLAY_CHANGED = 531 % UInt32
const SDL_EVENT_WINDOW_DISPLAY_SCALE_CHANGED = 532 % UInt32
const SDL_EVENT_WINDOW_SAFE_AREA_CHANGED = 533 % UInt32
const SDL_EVENT_WINDOW_OCCLUDED = 534 % UInt32
const SDL_EVENT_WINDOW_ENTER_FULLSCREEN = 535 % UInt32
const SDL_EVENT_WINDOW_LEAVE_FULLSCREEN = 536 % UInt32
const SDL_EVENT_WINDOW_DESTROYED = 537 % UInt32
const SDL_EVENT_WINDOW_HDR_STATE_CHANGED = 538 % UInt32
const SDL_EVENT_WINDOW_FIRST = 514 % UInt32
const SDL_EVENT_WINDOW_LAST = 538 % UInt32
const SDL_EVENT_KEY_DOWN = 768 % UInt32
const SDL_EVENT_KEY_UP = 769 % UInt32
const SDL_EVENT_TEXT_EDITING = 770 % UInt32
const SDL_EVENT_TEXT_INPUT = 771 % UInt32
const SDL_EVENT_KEYMAP_CHANGED = 772 % UInt32
const SDL_EVENT_KEYBOARD_ADDED = 773 % UInt32
const SDL_EVENT_KEYBOARD_REMOVED = 774 % UInt32
const SDL_EVENT_TEXT_EDITING_CANDIDATES = 775 % UInt32
const SDL_EVENT_SCREEN_KEYBOARD_SHOWN = 776 % UInt32
const SDL_EVENT_SCREEN_KEYBOARD_HIDDEN = 777 % UInt32
const SDL_EVENT_MOUSE_MOTION = 1024 % UInt32
const SDL_EVENT_MOUSE_BUTTON_DOWN = 1025 % UInt32
const SDL_EVENT_MOUSE_BUTTON_UP = 1026 % UInt32
const SDL_EVENT_MOUSE_WHEEL = 1027 % UInt32
const SDL_EVENT_MOUSE_ADDED = 1028 % UInt32
const SDL_EVENT_MOUSE_REMOVED = 1029 % UInt32
const SDL_EVENT_JOYSTICK_AXIS_MOTION = 1536 % UInt32
const SDL_EVENT_JOYSTICK_BALL_MOTION = 1537 % UInt32
const SDL_EVENT_JOYSTICK_HAT_MOTION = 1538 % UInt32
const SDL_EVENT_JOYSTICK_BUTTON_DOWN = 1539 % UInt32
const SDL_EVENT_JOYSTICK_BUTTON_UP = 1540 % UInt32
const SDL_EVENT_JOYSTICK_ADDED = 1541 % UInt32
const SDL_EVENT_JOYSTICK_REMOVED = 1542 % UInt32
const SDL_EVENT_JOYSTICK_BATTERY_UPDATED = 1543 % UInt32
const SDL_EVENT_JOYSTICK_UPDATE_COMPLETE = 1544 % UInt32
const SDL_EVENT_GAMEPAD_AXIS_MOTION = 1616 % UInt32
const SDL_EVENT_GAMEPAD_BUTTON_DOWN = 1617 % UInt32
const SDL_EVENT_GAMEPAD_BUTTON_UP = 1618 % UInt32
const SDL_EVENT_GAMEPAD_ADDED = 1619 % UInt32
const SDL_EVENT_GAMEPAD_REMOVED = 1620 % UInt32
const SDL_EVENT_GAMEPAD_REMAPPED = 1621 % UInt32
const SDL_EVENT_GAMEPAD_TOUCHPAD_DOWN = 1622 % UInt32
const SDL_EVENT_GAMEPAD_TOUCHPAD_MOTION = 1623 % UInt32
const SDL_EVENT_GAMEPAD_TOUCHPAD_UP = 1624 % UInt32
const SDL_EVENT_GAMEPAD_SENSOR_UPDATE = 1625 % UInt32
const SDL_EVENT_GAMEPAD_UPDATE_COMPLETE = 1626 % UInt32
const SDL_EVENT_GAMEPAD_STEAM_HANDLE_UPDATED = 1627 % UInt32
const SDL_EVENT_FINGER_DOWN = 1792 % UInt32
const SDL_EVENT_FINGER_UP = 1793 % UInt32
const SDL_EVENT_FINGER_MOTION = 1794 % UInt32
const SDL_EVENT_FINGER_CANCELED = 1795 % UInt32
const SDL_EVENT_PINCH_BEGIN = 1808 % UInt32
const SDL_EVENT_PINCH_UPDATE = 1809 % UInt32
const SDL_EVENT_PINCH_END = 1810 % UInt32
const SDL_EVENT_CLIPBOARD_UPDATE = 2304 % UInt32
const SDL_EVENT_DROP_FILE = 4096 % UInt32
const SDL_EVENT_DROP_TEXT = 4097 % UInt32
const SDL_EVENT_DROP_BEGIN = 4098 % UInt32
const SDL_EVENT_DROP_COMPLETE = 4099 % UInt32
const SDL_EVENT_DROP_POSITION = 4100 % UInt32
const SDL_EVENT_AUDIO_DEVICE_ADDED = 4352 % UInt32
const SDL_EVENT_AUDIO_DEVICE_REMOVED = 4353 % UInt32
const SDL_EVENT_AUDIO_DEVICE_FORMAT_CHANGED = 4354 % UInt32
const SDL_EVENT_SENSOR_UPDATE = 4608 % UInt32
const SDL_EVENT_PEN_PROXIMITY_IN = 4864 % UInt32
const SDL_EVENT_PEN_PROXIMITY_OUT = 4865 % UInt32
const SDL_EVENT_PEN_DOWN = 4866 % UInt32
const SDL_EVENT_PEN_UP = 4867 % UInt32
const SDL_EVENT_PEN_BUTTON_DOWN = 4868 % UInt32
const SDL_EVENT_PEN_BUTTON_UP = 4869 % UInt32
const SDL_EVENT_PEN_MOTION = 4870 % UInt32
const SDL_EVENT_PEN_AXIS = 4871 % UInt32
const SDL_EVENT_CAMERA_DEVICE_ADDED = 5120 % UInt32
const SDL_EVENT_CAMERA_DEVICE_REMOVED = 5121 % UInt32
const SDL_EVENT_CAMERA_DEVICE_APPROVED = 5122 % UInt32
const SDL_EVENT_CAMERA_DEVICE_DENIED = 5123 % UInt32
const SDL_EVENT_RENDER_TARGETS_RESET = 8192 % UInt32
const SDL_EVENT_RENDER_DEVICE_RESET = 8193 % UInt32
const SDL_EVENT_RENDER_DEVICE_LOST = 8194 % UInt32
const SDL_EVENT_PRIVATE0 = 16384 % UInt32
const SDL_EVENT_PRIVATE1 = 16385 % UInt32
const SDL_EVENT_PRIVATE2 = 16386 % UInt32
const SDL_EVENT_PRIVATE3 = 16387 % UInt32
const SDL_EVENT_POLL_SENTINEL = 32512 % UInt32
const SDL_EVENT_USER = 32768 % UInt32
const SDL_EVENT_LAST = 65535 % UInt32
const SDL_EVENT_ENUM_PADDING = 2147483647 % UInt32

struct SDL_CommonEvent
    type::Uint32
    reserved::Uint32
    timestamp::Uint64
end

const SDL_DisplayID = Uint32

struct SDL_DisplayEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    displayID::SDL_DisplayID
    data1::Sint32
    data2::Sint32
end

const SDL_WindowID = Uint32

struct SDL_WindowEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    data1::Sint32
    data2::Sint32
end

const SDL_KeyboardID = Uint32

struct SDL_KeyboardDeviceEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_KeyboardID
end

const SDL_Scancode = UInt32
const SDL_SCANCODE_UNKNOWN = 0 % UInt32
const SDL_SCANCODE_A = 4 % UInt32
const SDL_SCANCODE_B = 5 % UInt32
const SDL_SCANCODE_C = 6 % UInt32
const SDL_SCANCODE_D = 7 % UInt32
const SDL_SCANCODE_E = 8 % UInt32
const SDL_SCANCODE_F = 9 % UInt32
const SDL_SCANCODE_G = 10 % UInt32
const SDL_SCANCODE_H = 11 % UInt32
const SDL_SCANCODE_I = 12 % UInt32
const SDL_SCANCODE_J = 13 % UInt32
const SDL_SCANCODE_K = 14 % UInt32
const SDL_SCANCODE_L = 15 % UInt32
const SDL_SCANCODE_M = 16 % UInt32
const SDL_SCANCODE_N = 17 % UInt32
const SDL_SCANCODE_O = 18 % UInt32
const SDL_SCANCODE_P = 19 % UInt32
const SDL_SCANCODE_Q = 20 % UInt32
const SDL_SCANCODE_R = 21 % UInt32
const SDL_SCANCODE_S = 22 % UInt32
const SDL_SCANCODE_T = 23 % UInt32
const SDL_SCANCODE_U = 24 % UInt32
const SDL_SCANCODE_V = 25 % UInt32
const SDL_SCANCODE_W = 26 % UInt32
const SDL_SCANCODE_X = 27 % UInt32
const SDL_SCANCODE_Y = 28 % UInt32
const SDL_SCANCODE_Z = 29 % UInt32
const SDL_SCANCODE_1 = 30 % UInt32
const SDL_SCANCODE_2 = 31 % UInt32
const SDL_SCANCODE_3 = 32 % UInt32
const SDL_SCANCODE_4 = 33 % UInt32
const SDL_SCANCODE_5 = 34 % UInt32
const SDL_SCANCODE_6 = 35 % UInt32
const SDL_SCANCODE_7 = 36 % UInt32
const SDL_SCANCODE_8 = 37 % UInt32
const SDL_SCANCODE_9 = 38 % UInt32
const SDL_SCANCODE_0 = 39 % UInt32
const SDL_SCANCODE_RETURN = 40 % UInt32
const SDL_SCANCODE_ESCAPE = 41 % UInt32
const SDL_SCANCODE_BACKSPACE = 42 % UInt32
const SDL_SCANCODE_TAB = 43 % UInt32
const SDL_SCANCODE_SPACE = 44 % UInt32
const SDL_SCANCODE_MINUS = 45 % UInt32
const SDL_SCANCODE_EQUALS = 46 % UInt32
const SDL_SCANCODE_LEFTBRACKET = 47 % UInt32
const SDL_SCANCODE_RIGHTBRACKET = 48 % UInt32
const SDL_SCANCODE_BACKSLASH = 49 % UInt32
const SDL_SCANCODE_NONUSHASH = 50 % UInt32
const SDL_SCANCODE_SEMICOLON = 51 % UInt32
const SDL_SCANCODE_APOSTROPHE = 52 % UInt32
const SDL_SCANCODE_GRAVE = 53 % UInt32
const SDL_SCANCODE_COMMA = 54 % UInt32
const SDL_SCANCODE_PERIOD = 55 % UInt32
const SDL_SCANCODE_SLASH = 56 % UInt32
const SDL_SCANCODE_CAPSLOCK = 57 % UInt32
const SDL_SCANCODE_F1 = 58 % UInt32
const SDL_SCANCODE_F2 = 59 % UInt32
const SDL_SCANCODE_F3 = 60 % UInt32
const SDL_SCANCODE_F4 = 61 % UInt32
const SDL_SCANCODE_F5 = 62 % UInt32
const SDL_SCANCODE_F6 = 63 % UInt32
const SDL_SCANCODE_F7 = 64 % UInt32
const SDL_SCANCODE_F8 = 65 % UInt32
const SDL_SCANCODE_F9 = 66 % UInt32
const SDL_SCANCODE_F10 = 67 % UInt32
const SDL_SCANCODE_F11 = 68 % UInt32
const SDL_SCANCODE_F12 = 69 % UInt32
const SDL_SCANCODE_PRINTSCREEN = 70 % UInt32
const SDL_SCANCODE_SCROLLLOCK = 71 % UInt32
const SDL_SCANCODE_PAUSE = 72 % UInt32
const SDL_SCANCODE_INSERT = 73 % UInt32
const SDL_SCANCODE_HOME = 74 % UInt32
const SDL_SCANCODE_PAGEUP = 75 % UInt32
const SDL_SCANCODE_DELETE = 76 % UInt32
const SDL_SCANCODE_END = 77 % UInt32
const SDL_SCANCODE_PAGEDOWN = 78 % UInt32
const SDL_SCANCODE_RIGHT = 79 % UInt32
const SDL_SCANCODE_LEFT = 80 % UInt32
const SDL_SCANCODE_DOWN = 81 % UInt32
const SDL_SCANCODE_UP = 82 % UInt32
const SDL_SCANCODE_NUMLOCKCLEAR = 83 % UInt32
const SDL_SCANCODE_KP_DIVIDE = 84 % UInt32
const SDL_SCANCODE_KP_MULTIPLY = 85 % UInt32
const SDL_SCANCODE_KP_MINUS = 86 % UInt32
const SDL_SCANCODE_KP_PLUS = 87 % UInt32
const SDL_SCANCODE_KP_ENTER = 88 % UInt32
const SDL_SCANCODE_KP_1 = 89 % UInt32
const SDL_SCANCODE_KP_2 = 90 % UInt32
const SDL_SCANCODE_KP_3 = 91 % UInt32
const SDL_SCANCODE_KP_4 = 92 % UInt32
const SDL_SCANCODE_KP_5 = 93 % UInt32
const SDL_SCANCODE_KP_6 = 94 % UInt32
const SDL_SCANCODE_KP_7 = 95 % UInt32
const SDL_SCANCODE_KP_8 = 96 % UInt32
const SDL_SCANCODE_KP_9 = 97 % UInt32
const SDL_SCANCODE_KP_0 = 98 % UInt32
const SDL_SCANCODE_KP_PERIOD = 99 % UInt32
const SDL_SCANCODE_NONUSBACKSLASH = 100 % UInt32
const SDL_SCANCODE_APPLICATION = 101 % UInt32
const SDL_SCANCODE_POWER = 102 % UInt32
const SDL_SCANCODE_KP_EQUALS = 103 % UInt32
const SDL_SCANCODE_F13 = 104 % UInt32
const SDL_SCANCODE_F14 = 105 % UInt32
const SDL_SCANCODE_F15 = 106 % UInt32
const SDL_SCANCODE_F16 = 107 % UInt32
const SDL_SCANCODE_F17 = 108 % UInt32
const SDL_SCANCODE_F18 = 109 % UInt32
const SDL_SCANCODE_F19 = 110 % UInt32
const SDL_SCANCODE_F20 = 111 % UInt32
const SDL_SCANCODE_F21 = 112 % UInt32
const SDL_SCANCODE_F22 = 113 % UInt32
const SDL_SCANCODE_F23 = 114 % UInt32
const SDL_SCANCODE_F24 = 115 % UInt32
const SDL_SCANCODE_EXECUTE = 116 % UInt32
const SDL_SCANCODE_HELP = 117 % UInt32
const SDL_SCANCODE_MENU = 118 % UInt32
const SDL_SCANCODE_SELECT = 119 % UInt32
const SDL_SCANCODE_STOP = 120 % UInt32
const SDL_SCANCODE_AGAIN = 121 % UInt32
const SDL_SCANCODE_UNDO = 122 % UInt32
const SDL_SCANCODE_CUT = 123 % UInt32
const SDL_SCANCODE_COPY = 124 % UInt32
const SDL_SCANCODE_PASTE = 125 % UInt32
const SDL_SCANCODE_FIND = 126 % UInt32
const SDL_SCANCODE_MUTE = 127 % UInt32
const SDL_SCANCODE_VOLUMEUP = 128 % UInt32
const SDL_SCANCODE_VOLUMEDOWN = 129 % UInt32
const SDL_SCANCODE_KP_COMMA = 133 % UInt32
const SDL_SCANCODE_KP_EQUALSAS400 = 134 % UInt32
const SDL_SCANCODE_INTERNATIONAL1 = 135 % UInt32
const SDL_SCANCODE_INTERNATIONAL2 = 136 % UInt32
const SDL_SCANCODE_INTERNATIONAL3 = 137 % UInt32
const SDL_SCANCODE_INTERNATIONAL4 = 138 % UInt32
const SDL_SCANCODE_INTERNATIONAL5 = 139 % UInt32
const SDL_SCANCODE_INTERNATIONAL6 = 140 % UInt32
const SDL_SCANCODE_INTERNATIONAL7 = 141 % UInt32
const SDL_SCANCODE_INTERNATIONAL8 = 142 % UInt32
const SDL_SCANCODE_INTERNATIONAL9 = 143 % UInt32
const SDL_SCANCODE_LANG1 = 144 % UInt32
const SDL_SCANCODE_LANG2 = 145 % UInt32
const SDL_SCANCODE_LANG3 = 146 % UInt32
const SDL_SCANCODE_LANG4 = 147 % UInt32
const SDL_SCANCODE_LANG5 = 148 % UInt32
const SDL_SCANCODE_LANG6 = 149 % UInt32
const SDL_SCANCODE_LANG7 = 150 % UInt32
const SDL_SCANCODE_LANG8 = 151 % UInt32
const SDL_SCANCODE_LANG9 = 152 % UInt32
const SDL_SCANCODE_ALTERASE = 153 % UInt32
const SDL_SCANCODE_SYSREQ = 154 % UInt32
const SDL_SCANCODE_CANCEL = 155 % UInt32
const SDL_SCANCODE_CLEAR = 156 % UInt32
const SDL_SCANCODE_PRIOR = 157 % UInt32
const SDL_SCANCODE_RETURN2 = 158 % UInt32
const SDL_SCANCODE_SEPARATOR = 159 % UInt32
const SDL_SCANCODE_OUT = 160 % UInt32
const SDL_SCANCODE_OPER = 161 % UInt32
const SDL_SCANCODE_CLEARAGAIN = 162 % UInt32
const SDL_SCANCODE_CRSEL = 163 % UInt32
const SDL_SCANCODE_EXSEL = 164 % UInt32
const SDL_SCANCODE_FRONT = 165 % UInt32
const SDL_SCANCODE_KP_00 = 176 % UInt32
const SDL_SCANCODE_KP_000 = 177 % UInt32
const SDL_SCANCODE_THOUSANDSSEPARATOR = 178 % UInt32
const SDL_SCANCODE_DECIMALSEPARATOR = 179 % UInt32
const SDL_SCANCODE_CURRENCYUNIT = 180 % UInt32
const SDL_SCANCODE_CURRENCYSUBUNIT = 181 % UInt32
const SDL_SCANCODE_KP_LEFTPAREN = 182 % UInt32
const SDL_SCANCODE_KP_RIGHTPAREN = 183 % UInt32
const SDL_SCANCODE_KP_LEFTBRACE = 184 % UInt32
const SDL_SCANCODE_KP_RIGHTBRACE = 185 % UInt32
const SDL_SCANCODE_KP_TAB = 186 % UInt32
const SDL_SCANCODE_KP_BACKSPACE = 187 % UInt32
const SDL_SCANCODE_KP_A = 188 % UInt32
const SDL_SCANCODE_KP_B = 189 % UInt32
const SDL_SCANCODE_KP_C = 190 % UInt32
const SDL_SCANCODE_KP_D = 191 % UInt32
const SDL_SCANCODE_KP_E = 192 % UInt32
const SDL_SCANCODE_KP_F = 193 % UInt32
const SDL_SCANCODE_KP_XOR = 194 % UInt32
const SDL_SCANCODE_KP_POWER = 195 % UInt32
const SDL_SCANCODE_KP_PERCENT = 196 % UInt32
const SDL_SCANCODE_KP_LESS = 197 % UInt32
const SDL_SCANCODE_KP_GREATER = 198 % UInt32
const SDL_SCANCODE_KP_AMPERSAND = 199 % UInt32
const SDL_SCANCODE_KP_DBLAMPERSAND = 200 % UInt32
const SDL_SCANCODE_KP_VERTICALBAR = 201 % UInt32
const SDL_SCANCODE_KP_DBLVERTICALBAR = 202 % UInt32
const SDL_SCANCODE_KP_COLON = 203 % UInt32
const SDL_SCANCODE_KP_HASH = 204 % UInt32
const SDL_SCANCODE_KP_SPACE = 205 % UInt32
const SDL_SCANCODE_KP_AT = 206 % UInt32
const SDL_SCANCODE_KP_EXCLAM = 207 % UInt32
const SDL_SCANCODE_KP_MEMSTORE = 208 % UInt32
const SDL_SCANCODE_KP_MEMRECALL = 209 % UInt32
const SDL_SCANCODE_KP_MEMCLEAR = 210 % UInt32
const SDL_SCANCODE_KP_MEMADD = 211 % UInt32
const SDL_SCANCODE_KP_MEMSUBTRACT = 212 % UInt32
const SDL_SCANCODE_KP_MEMMULTIPLY = 213 % UInt32
const SDL_SCANCODE_KP_MEMDIVIDE = 214 % UInt32
const SDL_SCANCODE_KP_PLUSMINUS = 215 % UInt32
const SDL_SCANCODE_KP_CLEAR = 216 % UInt32
const SDL_SCANCODE_KP_CLEARENTRY = 217 % UInt32
const SDL_SCANCODE_KP_BINARY = 218 % UInt32
const SDL_SCANCODE_KP_OCTAL = 219 % UInt32
const SDL_SCANCODE_KP_DECIMAL = 220 % UInt32
const SDL_SCANCODE_KP_HEXADECIMAL = 221 % UInt32
const SDL_SCANCODE_LCTRL = 224 % UInt32
const SDL_SCANCODE_LSHIFT = 225 % UInt32
const SDL_SCANCODE_LALT = 226 % UInt32
const SDL_SCANCODE_LGUI = 227 % UInt32
const SDL_SCANCODE_RCTRL = 228 % UInt32
const SDL_SCANCODE_RSHIFT = 229 % UInt32
const SDL_SCANCODE_RALT = 230 % UInt32
const SDL_SCANCODE_RGUI = 231 % UInt32
const SDL_SCANCODE_MODE = 257 % UInt32
const SDL_SCANCODE_SLEEP = 258 % UInt32
const SDL_SCANCODE_WAKE = 259 % UInt32
const SDL_SCANCODE_CHANNEL_INCREMENT = 260 % UInt32
const SDL_SCANCODE_CHANNEL_DECREMENT = 261 % UInt32
const SDL_SCANCODE_MEDIA_PLAY = 262 % UInt32
const SDL_SCANCODE_MEDIA_PAUSE = 263 % UInt32
const SDL_SCANCODE_MEDIA_RECORD = 264 % UInt32
const SDL_SCANCODE_MEDIA_FAST_FORWARD = 265 % UInt32
const SDL_SCANCODE_MEDIA_REWIND = 266 % UInt32
const SDL_SCANCODE_MEDIA_NEXT_TRACK = 267 % UInt32
const SDL_SCANCODE_MEDIA_PREVIOUS_TRACK = 268 % UInt32
const SDL_SCANCODE_MEDIA_STOP = 269 % UInt32
const SDL_SCANCODE_MEDIA_EJECT = 270 % UInt32
const SDL_SCANCODE_MEDIA_PLAY_PAUSE = 271 % UInt32
const SDL_SCANCODE_MEDIA_SELECT = 272 % UInt32
const SDL_SCANCODE_AC_NEW = 273 % UInt32
const SDL_SCANCODE_AC_OPEN = 274 % UInt32
const SDL_SCANCODE_AC_CLOSE = 275 % UInt32
const SDL_SCANCODE_AC_EXIT = 276 % UInt32
const SDL_SCANCODE_AC_SAVE = 277 % UInt32
const SDL_SCANCODE_AC_PRINT = 278 % UInt32
const SDL_SCANCODE_AC_PROPERTIES = 279 % UInt32
const SDL_SCANCODE_AC_SEARCH = 280 % UInt32
const SDL_SCANCODE_AC_HOME = 281 % UInt32
const SDL_SCANCODE_AC_BACK = 282 % UInt32
const SDL_SCANCODE_AC_FORWARD = 283 % UInt32
const SDL_SCANCODE_AC_STOP = 284 % UInt32
const SDL_SCANCODE_AC_REFRESH = 285 % UInt32
const SDL_SCANCODE_AC_BOOKMARKS = 286 % UInt32
const SDL_SCANCODE_SOFTLEFT = 287 % UInt32
const SDL_SCANCODE_SOFTRIGHT = 288 % UInt32
const SDL_SCANCODE_CALL = 289 % UInt32
const SDL_SCANCODE_ENDCALL = 290 % UInt32
const SDL_SCANCODE_RESERVED = 400 % UInt32
const SDL_SCANCODE_COUNT = 512 % UInt32

const SDL_Keycode = Uint32

const SDL_Keymod = Uint16

struct SDL_KeyboardEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_KeyboardID
    scancode::SDL_Scancode
    key::SDL_Keycode
    mod::SDL_Keymod
    raw::Uint16
    down::Bool
    repeat::Bool
end

struct SDL_TextEditingEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    text::Ptr{Cchar}
    start::Sint32
    length::Sint32
end

struct SDL_TextEditingCandidatesEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    candidates::Ptr{Ptr{Cchar}}
    num_candidates::Sint32
    selected_candidate::Sint32
    horizontal::Bool
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
end

struct SDL_TextInputEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    text::Ptr{Cchar}
end

const SDL_MouseID = Uint32

struct SDL_MouseDeviceEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_MouseID
end

const SDL_MouseButtonFlags = Uint32

struct SDL_MouseMotionEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_MouseID
    state::SDL_MouseButtonFlags
    x::Cfloat
    y::Cfloat
    xrel::Cfloat
    yrel::Cfloat
end

struct SDL_MouseButtonEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_MouseID
    button::Uint8
    down::Bool
    clicks::Uint8
    padding::Uint8
    x::Cfloat
    y::Cfloat
end

const SDL_MouseWheelDirection = UInt32
const SDL_MOUSEWHEEL_NORMAL = 0 % UInt32
const SDL_MOUSEWHEEL_FLIPPED = 1 % UInt32

struct SDL_MouseWheelEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_MouseID
    x::Cfloat
    y::Cfloat
    direction::SDL_MouseWheelDirection
    mouse_x::Cfloat
    mouse_y::Cfloat
    integer_x::Sint32
    integer_y::Sint32
end

const SDL_JoystickID = Uint32

const Sint16 = Int16

struct SDL_JoyAxisEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    axis::Uint8
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
    value::Sint16
    padding4::Uint16
end

struct SDL_JoyBallEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    ball::Uint8
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
    xrel::Sint16
    yrel::Sint16
end

struct SDL_JoyHatEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    hat::Uint8
    value::Uint8
    padding1::Uint8
    padding2::Uint8
end

struct SDL_JoyButtonEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    button::Uint8
    down::Bool
    padding1::Uint8
    padding2::Uint8
end

struct SDL_JoyDeviceEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
end

const SDL_PowerState = Int32
const SDL_POWERSTATE_ERROR = -1 % Int32
const SDL_POWERSTATE_UNKNOWN = 0 % Int32
const SDL_POWERSTATE_ON_BATTERY = 1 % Int32
const SDL_POWERSTATE_NO_BATTERY = 2 % Int32
const SDL_POWERSTATE_CHARGING = 3 % Int32
const SDL_POWERSTATE_CHARGED = 4 % Int32

struct SDL_JoyBatteryEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    state::SDL_PowerState
    percent::Cint
end

struct SDL_GamepadAxisEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    axis::Uint8
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
    value::Sint16
    padding4::Uint16
end

struct SDL_GamepadButtonEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    button::Uint8
    down::Bool
    padding1::Uint8
    padding2::Uint8
end

struct SDL_GamepadDeviceEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
end

struct SDL_GamepadTouchpadEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    touchpad::Sint32
    finger::Sint32
    x::Cfloat
    y::Cfloat
    pressure::Cfloat
end

struct SDL_GamepadSensorEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_JoystickID
    sensor::Sint32
    data::NTuple{3, Cfloat}
    sensor_timestamp::Uint64
end

struct SDL_AudioDeviceEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_AudioDeviceID
    recording::Bool
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
end

struct SDL_CameraDeviceEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_CameraID
end

struct SDL_RenderEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
end

const SDL_TouchID = Uint64

const SDL_FingerID = Uint64

struct SDL_TouchFingerEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    touchID::SDL_TouchID
    fingerID::SDL_FingerID
    x::Cfloat
    y::Cfloat
    dx::Cfloat
    dy::Cfloat
    pressure::Cfloat
    windowID::SDL_WindowID
end

struct SDL_PinchFingerEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    scale::Cfloat
    windowID::SDL_WindowID
end

const SDL_PenID = Uint32

const SDL_PenInputFlags = Uint32

const SDL_PenDeviceType = Int32
const SDL_PEN_DEVICE_TYPE_INVALID = -1 % Int32
const SDL_PEN_DEVICE_TYPE_UNKNOWN = 0 % Int32
const SDL_PEN_DEVICE_TYPE_DIRECT = 1 % Int32
const SDL_PEN_DEVICE_TYPE_INDIRECT = 2 % Int32

struct SDL_PenProximityEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    device_type::SDL_PenDeviceType
end

struct SDL_PenMotionEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    device_type::SDL_PenDeviceType
end

struct SDL_PenTouchEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    eraser::Bool
    down::Bool
    device_type::SDL_PenDeviceType
end

struct SDL_PenButtonEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    button::Uint8
    down::Bool
    device_type::SDL_PenDeviceType
end

const SDL_PenAxis = UInt32
const SDL_PEN_AXIS_PRESSURE = 0 % UInt32
const SDL_PEN_AXIS_XTILT = 1 % UInt32
const SDL_PEN_AXIS_YTILT = 2 % UInt32
const SDL_PEN_AXIS_DISTANCE = 3 % UInt32
const SDL_PEN_AXIS_ROTATION = 4 % UInt32
const SDL_PEN_AXIS_SLIDER = 5 % UInt32
const SDL_PEN_AXIS_TANGENTIAL_PRESSURE = 6 % UInt32
const SDL_PEN_AXIS_COUNT = 7 % UInt32

struct SDL_PenAxisEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    axis::SDL_PenAxis
    value::Cfloat
    device_type::SDL_PenDeviceType
end

struct SDL_DropEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    x::Cfloat
    y::Cfloat
    source::Ptr{Cchar}
    data::Ptr{Cchar}
end

struct SDL_ClipboardEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    owner::Bool
    num_mime_types::Sint32
    mime_types::Ptr{Ptr{Cchar}}
end

const SDL_SensorID = Uint32

struct SDL_SensorEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
    which::SDL_SensorID
    data::NTuple{6, Cfloat}
    sensor_timestamp::Uint64
end

struct SDL_QuitEvent
    type::SDL_EventType
    reserved::Uint32
    timestamp::Uint64
end

struct SDL_UserEvent
    type::Uint32
    reserved::Uint32
    timestamp::Uint64
    windowID::SDL_WindowID
    code::Sint32
    data1::Ptr{Cvoid}
    data2::Ptr{Cvoid}
end

struct SDL_Event
    data::NTuple{128, UInt8}
end

function Base.getproperty(x::Ptr{SDL_Event}, f::Symbol)
    f === :type && return Ptr{Uint32}(x + 0)
    f === :common && return Ptr{SDL_CommonEvent}(x + 0)
    f === :display && return Ptr{SDL_DisplayEvent}(x + 0)
    f === :window && return Ptr{SDL_WindowEvent}(x + 0)
    f === :kdevice && return Ptr{SDL_KeyboardDeviceEvent}(x + 0)
    f === :key && return Ptr{SDL_KeyboardEvent}(x + 0)
    f === :edit && return Ptr{SDL_TextEditingEvent}(x + 0)
    f === :edit_candidates && return Ptr{SDL_TextEditingCandidatesEvent}(x + 0)
    f === :text && return Ptr{SDL_TextInputEvent}(x + 0)
    f === :mdevice && return Ptr{SDL_MouseDeviceEvent}(x + 0)
    f === :motion && return Ptr{SDL_MouseMotionEvent}(x + 0)
    f === :button && return Ptr{SDL_MouseButtonEvent}(x + 0)
    f === :wheel && return Ptr{SDL_MouseWheelEvent}(x + 0)
    f === :jdevice && return Ptr{SDL_JoyDeviceEvent}(x + 0)
    f === :jaxis && return Ptr{SDL_JoyAxisEvent}(x + 0)
    f === :jball && return Ptr{SDL_JoyBallEvent}(x + 0)
    f === :jhat && return Ptr{SDL_JoyHatEvent}(x + 0)
    f === :jbutton && return Ptr{SDL_JoyButtonEvent}(x + 0)
    f === :jbattery && return Ptr{SDL_JoyBatteryEvent}(x + 0)
    f === :gdevice && return Ptr{SDL_GamepadDeviceEvent}(x + 0)
    f === :gaxis && return Ptr{SDL_GamepadAxisEvent}(x + 0)
    f === :gbutton && return Ptr{SDL_GamepadButtonEvent}(x + 0)
    f === :gtouchpad && return Ptr{SDL_GamepadTouchpadEvent}(x + 0)
    f === :gsensor && return Ptr{SDL_GamepadSensorEvent}(x + 0)
    f === :adevice && return Ptr{SDL_AudioDeviceEvent}(x + 0)
    f === :cdevice && return Ptr{SDL_CameraDeviceEvent}(x + 0)
    f === :sensor && return Ptr{SDL_SensorEvent}(x + 0)
    f === :quit && return Ptr{SDL_QuitEvent}(x + 0)
    f === :user && return Ptr{SDL_UserEvent}(x + 0)
    f === :tfinger && return Ptr{SDL_TouchFingerEvent}(x + 0)
    f === :pinch && return Ptr{SDL_PinchFingerEvent}(x + 0)
    f === :pproximity && return Ptr{SDL_PenProximityEvent}(x + 0)
    f === :ptouch && return Ptr{SDL_PenTouchEvent}(x + 0)
    f === :pmotion && return Ptr{SDL_PenMotionEvent}(x + 0)
    f === :pbutton && return Ptr{SDL_PenButtonEvent}(x + 0)
    f === :paxis && return Ptr{SDL_PenAxisEvent}(x + 0)
    f === :render && return Ptr{SDL_RenderEvent}(x + 0)
    f === :drop && return Ptr{SDL_DropEvent}(x + 0)
    f === :clipboard && return Ptr{SDL_ClipboardEvent}(x + 0)
    f === :padding && return Ptr{NTuple{128, Uint8}}(x + 0)
    return getfield(x, f)
end

function Base.getproperty(x::SDL_Event, f::Symbol)
    r = Ref{SDL_Event}(x)
    ptr = Base.unsafe_convert(Ptr{SDL_Event}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{SDL_Event}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end

function Base.propertynames(x::SDL_Event, private::Bool = false)
    (:type, :common, :display, :window, :kdevice, :key, :edit, :edit_candidates, :text, :mdevice, :motion, :button, :wheel, :jdevice, :jaxis, :jball, :jhat, :jbutton, :jbattery, :gdevice, :gaxis, :gbutton, :gtouchpad, :gsensor, :adevice, :cdevice, :sensor, :quit, :user, :tfinger, :pinch, :pproximity, :ptouch, :pmotion, :pbutton, :paxis, :render, :drop, :clipboard, :padding, if private
            fieldnames(typeof(x))
        else
            ()
        end...)
end

function SDL_PumpEvents()
    @ccall libsdl3.SDL_PumpEvents()::Cvoid
end

const SDL_EventAction = UInt32
const SDL_ADDEVENT = 0 % UInt32
const SDL_PEEKEVENT = 1 % UInt32
const SDL_GETEVENT = 2 % UInt32

function SDL_PeepEvents(events, numevents, action, minType, maxType)
    @ccall libsdl3.SDL_PeepEvents(events::Ptr{SDL_Event}, numevents::Cint, action::SDL_EventAction, minType::Uint32, maxType::Uint32)::Cint
end

function SDL_HasEvent(type)
    @ccall libsdl3.SDL_HasEvent(type::Uint32)::Bool
end

function SDL_HasEvents(minType, maxType)
    @ccall libsdl3.SDL_HasEvents(minType::Uint32, maxType::Uint32)::Bool
end

function SDL_FlushEvent(type)
    @ccall libsdl3.SDL_FlushEvent(type::Uint32)::Cvoid
end

function SDL_FlushEvents(minType, maxType)
    @ccall libsdl3.SDL_FlushEvents(minType::Uint32, maxType::Uint32)::Cvoid
end

function SDL_PollEvent(event)
    @ccall libsdl3.SDL_PollEvent(event::Ptr{SDL_Event})::Bool
end

function SDL_WaitEvent(event)
    @ccall libsdl3.SDL_WaitEvent(event::Ptr{SDL_Event})::Bool
end

function SDL_WaitEventTimeout(event, timeoutMS)
    @ccall libsdl3.SDL_WaitEventTimeout(event::Ptr{SDL_Event}, timeoutMS::Sint32)::Bool
end

function SDL_PushEvent(event)
    @ccall libsdl3.SDL_PushEvent(event::Ptr{SDL_Event})::Bool
end

# typedef bool ( SDLCALL * SDL_EventFilter ) ( void * userdata , SDL_Event * event )
const SDL_EventFilter = Ptr{Cvoid}

function SDL_SetEventFilter(filter, userdata)
    @ccall libsdl3.SDL_SetEventFilter(filter::SDL_EventFilter, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_GetEventFilter(filter, userdata)
    @ccall libsdl3.SDL_GetEventFilter(filter::Ptr{SDL_EventFilter}, userdata::Ptr{Ptr{Cvoid}})::Bool
end

function SDL_AddEventWatch(filter, userdata)
    @ccall libsdl3.SDL_AddEventWatch(filter::SDL_EventFilter, userdata::Ptr{Cvoid})::Bool
end

function SDL_RemoveEventWatch(filter, userdata)
    @ccall libsdl3.SDL_RemoveEventWatch(filter::SDL_EventFilter, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_FilterEvents(filter, userdata)
    @ccall libsdl3.SDL_FilterEvents(filter::SDL_EventFilter, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_SetEventEnabled(type, enabled)
    @ccall libsdl3.SDL_SetEventEnabled(type::Uint32, enabled::Bool)::Cvoid
end

function SDL_EventEnabled(type)
    @ccall libsdl3.SDL_EventEnabled(type::Uint32)::Bool
end

function SDL_RegisterEvents(numevents)
    @ccall libsdl3.SDL_RegisterEvents(numevents::Cint)::Uint32
end

function SDL_GetWindowFromEvent(event)
    @ccall libsdl3.SDL_GetWindowFromEvent(event::Ptr{SDL_Event})::Ptr{SDL_Window}
end

function SDL_GetEventDescription(event, buf, buflen)
    @ccall libsdl3.SDL_GetEventDescription(event::Ptr{SDL_Event}, buf::Ptr{Cchar}, buflen::Cint)::Cint
end

function SDL_GetBasePath()
    @ccall libsdl3.SDL_GetBasePath()::Ptr{Cchar}
end

function SDL_GetPrefPath(org, app)
    @ccall libsdl3.SDL_GetPrefPath(org::Ptr{Cchar}, app::Ptr{Cchar})::Ptr{Cchar}
end

const SDL_Folder = UInt32
const SDL_FOLDER_HOME = 0 % UInt32
const SDL_FOLDER_DESKTOP = 1 % UInt32
const SDL_FOLDER_DOCUMENTS = 2 % UInt32
const SDL_FOLDER_DOWNLOADS = 3 % UInt32
const SDL_FOLDER_MUSIC = 4 % UInt32
const SDL_FOLDER_PICTURES = 5 % UInt32
const SDL_FOLDER_PUBLICSHARE = 6 % UInt32
const SDL_FOLDER_SAVEDGAMES = 7 % UInt32
const SDL_FOLDER_SCREENSHOTS = 8 % UInt32
const SDL_FOLDER_TEMPLATES = 9 % UInt32
const SDL_FOLDER_VIDEOS = 10 % UInt32
const SDL_FOLDER_COUNT = 11 % UInt32

function SDL_GetUserFolder(folder)
    @ccall libsdl3.SDL_GetUserFolder(folder::SDL_Folder)::Ptr{Cchar}
end

const SDL_PathType = UInt32
const SDL_PATHTYPE_NONE = 0 % UInt32
const SDL_PATHTYPE_FILE = 1 % UInt32
const SDL_PATHTYPE_DIRECTORY = 2 % UInt32
const SDL_PATHTYPE_OTHER = 3 % UInt32

const SDL_Time = Sint64

struct SDL_PathInfo
    type::SDL_PathType
    size::Uint64
    create_time::SDL_Time
    modify_time::SDL_Time
    access_time::SDL_Time
end

const SDL_GlobFlags = Uint32

function SDL_CreateDirectory(path)
    @ccall libsdl3.SDL_CreateDirectory(path::Ptr{Cchar})::Bool
end

const SDL_EnumerationResult = UInt32
const SDL_ENUM_CONTINUE = 0 % UInt32
const SDL_ENUM_SUCCESS = 1 % UInt32
const SDL_ENUM_FAILURE = 2 % UInt32

# typedef SDL_EnumerationResult ( SDLCALL * SDL_EnumerateDirectoryCallback ) ( void * userdata , const char * dirname , const char * fname )
const SDL_EnumerateDirectoryCallback = Ptr{Cvoid}

function SDL_EnumerateDirectory(path, callback, userdata)
    @ccall libsdl3.SDL_EnumerateDirectory(path::Ptr{Cchar}, callback::SDL_EnumerateDirectoryCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_RemovePath(path)
    @ccall libsdl3.SDL_RemovePath(path::Ptr{Cchar})::Bool
end

function SDL_RenamePath(oldpath, newpath)
    @ccall libsdl3.SDL_RenamePath(oldpath::Ptr{Cchar}, newpath::Ptr{Cchar})::Bool
end

function SDL_CopyFile(oldpath, newpath)
    @ccall libsdl3.SDL_CopyFile(oldpath::Ptr{Cchar}, newpath::Ptr{Cchar})::Bool
end

function SDL_GetPathInfo(path, info)
    @ccall libsdl3.SDL_GetPathInfo(path::Ptr{Cchar}, info::Ptr{SDL_PathInfo})::Bool
end

function SDL_GlobDirectory(path, pattern, flags, count)
    @ccall libsdl3.SDL_GlobDirectory(path::Ptr{Cchar}, pattern::Ptr{Cchar}, flags::SDL_GlobFlags, count::Ptr{Cint})::Ptr{Ptr{Cchar}}
end

function SDL_GetCurrentDirectory()
    @ccall libsdl3.SDL_GetCurrentDirectory()::Ptr{Cchar}
end

mutable struct SDL_Gamepad end

const SDL_GamepadType = UInt32
const SDL_GAMEPAD_TYPE_UNKNOWN = 0 % UInt32
const SDL_GAMEPAD_TYPE_STANDARD = 1 % UInt32
const SDL_GAMEPAD_TYPE_XBOX360 = 2 % UInt32
const SDL_GAMEPAD_TYPE_XBOXONE = 3 % UInt32
const SDL_GAMEPAD_TYPE_PS3 = 4 % UInt32
const SDL_GAMEPAD_TYPE_PS4 = 5 % UInt32
const SDL_GAMEPAD_TYPE_PS5 = 6 % UInt32
const SDL_GAMEPAD_TYPE_NINTENDO_SWITCH_PRO = 7 % UInt32
const SDL_GAMEPAD_TYPE_NINTENDO_SWITCH_JOYCON_LEFT = 8 % UInt32
const SDL_GAMEPAD_TYPE_NINTENDO_SWITCH_JOYCON_RIGHT = 9 % UInt32
const SDL_GAMEPAD_TYPE_NINTENDO_SWITCH_JOYCON_PAIR = 10 % UInt32
const SDL_GAMEPAD_TYPE_GAMECUBE = 11 % UInt32
const SDL_GAMEPAD_TYPE_STEAM = 12 % UInt32
const SDL_GAMEPAD_TYPE_COUNT = 13 % UInt32

const SDL_GamepadButton = Int32
const SDL_GAMEPAD_BUTTON_INVALID = -1 % Int32
const SDL_GAMEPAD_BUTTON_SOUTH = 0 % Int32
const SDL_GAMEPAD_BUTTON_EAST = 1 % Int32
const SDL_GAMEPAD_BUTTON_WEST = 2 % Int32
const SDL_GAMEPAD_BUTTON_NORTH = 3 % Int32
const SDL_GAMEPAD_BUTTON_BACK = 4 % Int32
const SDL_GAMEPAD_BUTTON_GUIDE = 5 % Int32
const SDL_GAMEPAD_BUTTON_START = 6 % Int32
const SDL_GAMEPAD_BUTTON_LEFT_STICK = 7 % Int32
const SDL_GAMEPAD_BUTTON_RIGHT_STICK = 8 % Int32
const SDL_GAMEPAD_BUTTON_LEFT_SHOULDER = 9 % Int32
const SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER = 10 % Int32
const SDL_GAMEPAD_BUTTON_DPAD_UP = 11 % Int32
const SDL_GAMEPAD_BUTTON_DPAD_DOWN = 12 % Int32
const SDL_GAMEPAD_BUTTON_DPAD_LEFT = 13 % Int32
const SDL_GAMEPAD_BUTTON_DPAD_RIGHT = 14 % Int32
const SDL_GAMEPAD_BUTTON_MISC1 = 15 % Int32
const SDL_GAMEPAD_BUTTON_RIGHT_PADDLE1 = 16 % Int32
const SDL_GAMEPAD_BUTTON_LEFT_PADDLE1 = 17 % Int32
const SDL_GAMEPAD_BUTTON_RIGHT_PADDLE2 = 18 % Int32
const SDL_GAMEPAD_BUTTON_LEFT_PADDLE2 = 19 % Int32
const SDL_GAMEPAD_BUTTON_TOUCHPAD = 20 % Int32
const SDL_GAMEPAD_BUTTON_MISC2 = 21 % Int32
const SDL_GAMEPAD_BUTTON_MISC3 = 22 % Int32
const SDL_GAMEPAD_BUTTON_MISC4 = 23 % Int32
const SDL_GAMEPAD_BUTTON_MISC5 = 24 % Int32
const SDL_GAMEPAD_BUTTON_MISC6 = 25 % Int32
const SDL_GAMEPAD_BUTTON_COUNT = 26 % Int32

const SDL_GamepadButtonLabel = UInt32
const SDL_GAMEPAD_BUTTON_LABEL_UNKNOWN = 0 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_A = 1 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_B = 2 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_X = 3 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_Y = 4 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_CROSS = 5 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_CIRCLE = 6 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_SQUARE = 7 % UInt32
const SDL_GAMEPAD_BUTTON_LABEL_TRIANGLE = 8 % UInt32

const SDL_GamepadAxis = Int32
const SDL_GAMEPAD_AXIS_INVALID = -1 % Int32
const SDL_GAMEPAD_AXIS_LEFTX = 0 % Int32
const SDL_GAMEPAD_AXIS_LEFTY = 1 % Int32
const SDL_GAMEPAD_AXIS_RIGHTX = 2 % Int32
const SDL_GAMEPAD_AXIS_RIGHTY = 3 % Int32
const SDL_GAMEPAD_AXIS_LEFT_TRIGGER = 4 % Int32
const SDL_GAMEPAD_AXIS_RIGHT_TRIGGER = 5 % Int32
const SDL_GAMEPAD_AXIS_COUNT = 6 % Int32

const SDL_GamepadBindingType = UInt32
const SDL_GAMEPAD_BINDTYPE_NONE = 0 % UInt32
const SDL_GAMEPAD_BINDTYPE_BUTTON = 1 % UInt32
const SDL_GAMEPAD_BINDTYPE_AXIS = 2 % UInt32
const SDL_GAMEPAD_BINDTYPE_HAT = 3 % UInt32

struct __JL_Ctag_1
    data::NTuple{12, UInt8}
end

function Base.getproperty(x::Ptr{__JL_Ctag_1}, f::Symbol)
    f === :button && return Ptr{Cint}(x + 0)
    f === :axis && return Ptr{__JL_Ctag_2}(x + 0)
    f === :hat && return Ptr{__JL_Ctag_3}(x + 0)
    return getfield(x, f)
end

function Base.getproperty(x::__JL_Ctag_1, f::Symbol)
    r = Ref{__JL_Ctag_1}(x)
    ptr = Base.unsafe_convert(Ptr{__JL_Ctag_1}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{__JL_Ctag_1}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end

function Base.propertynames(x::__JL_Ctag_1, private::Bool = false)
    (:button, :axis, :hat, if private
            fieldnames(typeof(x))
        else
            ()
        end...)
end

struct __JL_Ctag_4
    data::NTuple{12, UInt8}
end

function Base.getproperty(x::Ptr{__JL_Ctag_4}, f::Symbol)
    f === :button && return Ptr{SDL_GamepadButton}(x + 0)
    f === :axis && return Ptr{__JL_Ctag_5}(x + 0)
    return getfield(x, f)
end

function Base.getproperty(x::__JL_Ctag_4, f::Symbol)
    r = Ref{__JL_Ctag_4}(x)
    ptr = Base.unsafe_convert(Ptr{__JL_Ctag_4}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{__JL_Ctag_4}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end

function Base.propertynames(x::__JL_Ctag_4, private::Bool = false)
    (:button, :axis, if private
            fieldnames(typeof(x))
        else
            ()
        end...)
end

struct SDL_GamepadBinding
    data::NTuple{32, UInt8}
end

function Base.getproperty(x::Ptr{SDL_GamepadBinding}, f::Symbol)
    f === :input_type && return Ptr{SDL_GamepadBindingType}(x + 0)
    f === :input && return Ptr{__JL_Ctag_1}(x + 4)
    f === :output_type && return Ptr{SDL_GamepadBindingType}(x + 16)
    f === :output && return Ptr{__JL_Ctag_4}(x + 20)
    return getfield(x, f)
end

function Base.getproperty(x::SDL_GamepadBinding, f::Symbol)
    r = Ref{SDL_GamepadBinding}(x)
    ptr = Base.unsafe_convert(Ptr{SDL_GamepadBinding}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{SDL_GamepadBinding}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end

function Base.propertynames(x::SDL_GamepadBinding, private::Bool = false)
    (:input_type, :input, :output_type, :output, if private
            fieldnames(typeof(x))
        else
            ()
        end...)
end

function SDL_AddGamepadMapping(mapping)
    @ccall libsdl3.SDL_AddGamepadMapping(mapping::Ptr{Cchar})::Cint
end

function SDL_AddGamepadMappingsFromIO(src, closeio)
    @ccall libsdl3.SDL_AddGamepadMappingsFromIO(src::Ptr{SDL_IOStream}, closeio::Bool)::Cint
end

function SDL_AddGamepadMappingsFromFile(file)
    @ccall libsdl3.SDL_AddGamepadMappingsFromFile(file::Ptr{Cchar})::Cint
end

function SDL_ReloadGamepadMappings()
    @ccall libsdl3.SDL_ReloadGamepadMappings()::Bool
end

function SDL_GetGamepadMappings(count)
    @ccall libsdl3.SDL_GetGamepadMappings(count::Ptr{Cint})::Ptr{Ptr{Cchar}}
end

struct SDL_GUID
    data::NTuple{16, Uint8}
end

function SDL_GetGamepadMappingForGUID(guid)
    @ccall libsdl3.SDL_GetGamepadMappingForGUID(guid::SDL_GUID)::Ptr{Cchar}
end

function SDL_GetGamepadMapping(gamepad)
    @ccall libsdl3.SDL_GetGamepadMapping(gamepad::Ptr{SDL_Gamepad})::Ptr{Cchar}
end

function SDL_SetGamepadMapping(instance_id, mapping)
    @ccall libsdl3.SDL_SetGamepadMapping(instance_id::SDL_JoystickID, mapping::Ptr{Cchar})::Bool
end

function SDL_HasGamepad()
    @ccall libsdl3.SDL_HasGamepad()::Bool
end

function SDL_GetGamepads(count)
    @ccall libsdl3.SDL_GetGamepads(count::Ptr{Cint})::Ptr{SDL_JoystickID}
end

function SDL_IsGamepad(instance_id)
    @ccall libsdl3.SDL_IsGamepad(instance_id::SDL_JoystickID)::Bool
end

function SDL_GetGamepadNameForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadNameForID(instance_id::SDL_JoystickID)::Ptr{Cchar}
end

function SDL_GetGamepadPathForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadPathForID(instance_id::SDL_JoystickID)::Ptr{Cchar}
end

function SDL_GetGamepadPlayerIndexForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadPlayerIndexForID(instance_id::SDL_JoystickID)::Cint
end

function SDL_GetGamepadGUIDForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadGUIDForID(instance_id::SDL_JoystickID)::SDL_GUID
end

function SDL_GetGamepadVendorForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadVendorForID(instance_id::SDL_JoystickID)::Uint16
end

function SDL_GetGamepadProductForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadProductForID(instance_id::SDL_JoystickID)::Uint16
end

function SDL_GetGamepadProductVersionForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadProductVersionForID(instance_id::SDL_JoystickID)::Uint16
end

function SDL_GetGamepadTypeForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadTypeForID(instance_id::SDL_JoystickID)::SDL_GamepadType
end

function SDL_GetRealGamepadTypeForID(instance_id)
    @ccall libsdl3.SDL_GetRealGamepadTypeForID(instance_id::SDL_JoystickID)::SDL_GamepadType
end

function SDL_GetGamepadMappingForID(instance_id)
    @ccall libsdl3.SDL_GetGamepadMappingForID(instance_id::SDL_JoystickID)::Ptr{Cchar}
end

function SDL_OpenGamepad(instance_id)
    @ccall libsdl3.SDL_OpenGamepad(instance_id::SDL_JoystickID)::Ptr{SDL_Gamepad}
end

function SDL_GetGamepadFromID(instance_id)
    @ccall libsdl3.SDL_GetGamepadFromID(instance_id::SDL_JoystickID)::Ptr{SDL_Gamepad}
end

function SDL_GetGamepadFromPlayerIndex(player_index)
    @ccall libsdl3.SDL_GetGamepadFromPlayerIndex(player_index::Cint)::Ptr{SDL_Gamepad}
end

function SDL_GetGamepadProperties(gamepad)
    @ccall libsdl3.SDL_GetGamepadProperties(gamepad::Ptr{SDL_Gamepad})::SDL_PropertiesID
end

function SDL_GetGamepadID(gamepad)
    @ccall libsdl3.SDL_GetGamepadID(gamepad::Ptr{SDL_Gamepad})::SDL_JoystickID
end

function SDL_GetGamepadName(gamepad)
    @ccall libsdl3.SDL_GetGamepadName(gamepad::Ptr{SDL_Gamepad})::Ptr{Cchar}
end

function SDL_GetGamepadPath(gamepad)
    @ccall libsdl3.SDL_GetGamepadPath(gamepad::Ptr{SDL_Gamepad})::Ptr{Cchar}
end

function SDL_GetGamepadType(gamepad)
    @ccall libsdl3.SDL_GetGamepadType(gamepad::Ptr{SDL_Gamepad})::SDL_GamepadType
end

function SDL_GetRealGamepadType(gamepad)
    @ccall libsdl3.SDL_GetRealGamepadType(gamepad::Ptr{SDL_Gamepad})::SDL_GamepadType
end

function SDL_GetGamepadPlayerIndex(gamepad)
    @ccall libsdl3.SDL_GetGamepadPlayerIndex(gamepad::Ptr{SDL_Gamepad})::Cint
end

function SDL_SetGamepadPlayerIndex(gamepad, player_index)
    @ccall libsdl3.SDL_SetGamepadPlayerIndex(gamepad::Ptr{SDL_Gamepad}, player_index::Cint)::Bool
end

function SDL_GetGamepadVendor(gamepad)
    @ccall libsdl3.SDL_GetGamepadVendor(gamepad::Ptr{SDL_Gamepad})::Uint16
end

function SDL_GetGamepadProduct(gamepad)
    @ccall libsdl3.SDL_GetGamepadProduct(gamepad::Ptr{SDL_Gamepad})::Uint16
end

function SDL_GetGamepadProductVersion(gamepad)
    @ccall libsdl3.SDL_GetGamepadProductVersion(gamepad::Ptr{SDL_Gamepad})::Uint16
end

function SDL_GetGamepadFirmwareVersion(gamepad)
    @ccall libsdl3.SDL_GetGamepadFirmwareVersion(gamepad::Ptr{SDL_Gamepad})::Uint16
end

function SDL_GetGamepadSerial(gamepad)
    @ccall libsdl3.SDL_GetGamepadSerial(gamepad::Ptr{SDL_Gamepad})::Ptr{Cchar}
end

function SDL_GetGamepadSteamHandle(gamepad)
    @ccall libsdl3.SDL_GetGamepadSteamHandle(gamepad::Ptr{SDL_Gamepad})::Uint64
end

const SDL_JoystickConnectionState = Int32
const SDL_JOYSTICK_CONNECTION_INVALID = -1 % Int32
const SDL_JOYSTICK_CONNECTION_UNKNOWN = 0 % Int32
const SDL_JOYSTICK_CONNECTION_WIRED = 1 % Int32
const SDL_JOYSTICK_CONNECTION_WIRELESS = 2 % Int32

function SDL_GetGamepadConnectionState(gamepad)
    @ccall libsdl3.SDL_GetGamepadConnectionState(gamepad::Ptr{SDL_Gamepad})::SDL_JoystickConnectionState
end

function SDL_GetGamepadPowerInfo(gamepad, percent)
    @ccall libsdl3.SDL_GetGamepadPowerInfo(gamepad::Ptr{SDL_Gamepad}, percent::Ptr{Cint})::SDL_PowerState
end

function SDL_GamepadConnected(gamepad)
    @ccall libsdl3.SDL_GamepadConnected(gamepad::Ptr{SDL_Gamepad})::Bool
end

mutable struct SDL_Joystick end

function SDL_GetGamepadJoystick(gamepad)
    @ccall libsdl3.SDL_GetGamepadJoystick(gamepad::Ptr{SDL_Gamepad})::Ptr{SDL_Joystick}
end

function SDL_SetGamepadEventsEnabled(enabled)
    @ccall libsdl3.SDL_SetGamepadEventsEnabled(enabled::Bool)::Cvoid
end

function SDL_GamepadEventsEnabled()
    @ccall libsdl3.SDL_GamepadEventsEnabled()::Bool
end

function SDL_GetGamepadBindings(gamepad, count)
    @ccall libsdl3.SDL_GetGamepadBindings(gamepad::Ptr{SDL_Gamepad}, count::Ptr{Cint})::Ptr{Ptr{SDL_GamepadBinding}}
end

function SDL_UpdateGamepads()
    @ccall libsdl3.SDL_UpdateGamepads()::Cvoid
end

function SDL_GetGamepadTypeFromString(str)
    @ccall libsdl3.SDL_GetGamepadTypeFromString(str::Ptr{Cchar})::SDL_GamepadType
end

function SDL_GetGamepadStringForType(type)
    @ccall libsdl3.SDL_GetGamepadStringForType(type::SDL_GamepadType)::Ptr{Cchar}
end

function SDL_GetGamepadAxisFromString(str)
    @ccall libsdl3.SDL_GetGamepadAxisFromString(str::Ptr{Cchar})::SDL_GamepadAxis
end

function SDL_GetGamepadStringForAxis(axis)
    @ccall libsdl3.SDL_GetGamepadStringForAxis(axis::SDL_GamepadAxis)::Ptr{Cchar}
end

function SDL_GamepadHasAxis(gamepad, axis)
    @ccall libsdl3.SDL_GamepadHasAxis(gamepad::Ptr{SDL_Gamepad}, axis::SDL_GamepadAxis)::Bool
end

function SDL_GetGamepadAxis(gamepad, axis)
    @ccall libsdl3.SDL_GetGamepadAxis(gamepad::Ptr{SDL_Gamepad}, axis::SDL_GamepadAxis)::Sint16
end

function SDL_GetGamepadButtonFromString(str)
    @ccall libsdl3.SDL_GetGamepadButtonFromString(str::Ptr{Cchar})::SDL_GamepadButton
end

function SDL_GetGamepadStringForButton(button)
    @ccall libsdl3.SDL_GetGamepadStringForButton(button::SDL_GamepadButton)::Ptr{Cchar}
end

function SDL_GamepadHasButton(gamepad, button)
    @ccall libsdl3.SDL_GamepadHasButton(gamepad::Ptr{SDL_Gamepad}, button::SDL_GamepadButton)::Bool
end

function SDL_GetGamepadButton(gamepad, button)
    @ccall libsdl3.SDL_GetGamepadButton(gamepad::Ptr{SDL_Gamepad}, button::SDL_GamepadButton)::Bool
end

function SDL_GetGamepadButtonLabelForType(type, button)
    @ccall libsdl3.SDL_GetGamepadButtonLabelForType(type::SDL_GamepadType, button::SDL_GamepadButton)::SDL_GamepadButtonLabel
end

function SDL_GetGamepadButtonLabel(gamepad, button)
    @ccall libsdl3.SDL_GetGamepadButtonLabel(gamepad::Ptr{SDL_Gamepad}, button::SDL_GamepadButton)::SDL_GamepadButtonLabel
end

function SDL_GetNumGamepadTouchpads(gamepad)
    @ccall libsdl3.SDL_GetNumGamepadTouchpads(gamepad::Ptr{SDL_Gamepad})::Cint
end

function SDL_GetNumGamepadTouchpadFingers(gamepad, touchpad)
    @ccall libsdl3.SDL_GetNumGamepadTouchpadFingers(gamepad::Ptr{SDL_Gamepad}, touchpad::Cint)::Cint
end

function SDL_GetGamepadTouchpadFinger(gamepad, touchpad, finger, down, x, y, pressure)
    @ccall libsdl3.SDL_GetGamepadTouchpadFinger(gamepad::Ptr{SDL_Gamepad}, touchpad::Cint, finger::Cint, down::Ptr{Bool}, x::Ptr{Cfloat}, y::Ptr{Cfloat}, pressure::Ptr{Cfloat})::Bool
end

const SDL_SensorType = Int32
const SDL_SENSOR_INVALID = -1 % Int32
const SDL_SENSOR_UNKNOWN = 0 % Int32
const SDL_SENSOR_ACCEL = 1 % Int32
const SDL_SENSOR_GYRO = 2 % Int32
const SDL_SENSOR_ACCEL_L = 3 % Int32
const SDL_SENSOR_GYRO_L = 4 % Int32
const SDL_SENSOR_ACCEL_R = 5 % Int32
const SDL_SENSOR_GYRO_R = 6 % Int32
const SDL_SENSOR_COUNT = 7 % Int32

function SDL_GamepadHasSensor(gamepad, type)
    @ccall libsdl3.SDL_GamepadHasSensor(gamepad::Ptr{SDL_Gamepad}, type::SDL_SensorType)::Bool
end

function SDL_SetGamepadSensorEnabled(gamepad, type, enabled)
    @ccall libsdl3.SDL_SetGamepadSensorEnabled(gamepad::Ptr{SDL_Gamepad}, type::SDL_SensorType, enabled::Bool)::Bool
end

function SDL_GamepadSensorEnabled(gamepad, type)
    @ccall libsdl3.SDL_GamepadSensorEnabled(gamepad::Ptr{SDL_Gamepad}, type::SDL_SensorType)::Bool
end

function SDL_GetGamepadSensorDataRate(gamepad, type)
    @ccall libsdl3.SDL_GetGamepadSensorDataRate(gamepad::Ptr{SDL_Gamepad}, type::SDL_SensorType)::Cfloat
end

function SDL_GetGamepadSensorData(gamepad, type, data, num_values)
    @ccall libsdl3.SDL_GetGamepadSensorData(gamepad::Ptr{SDL_Gamepad}, type::SDL_SensorType, data::Ptr{Cfloat}, num_values::Cint)::Bool
end

function SDL_RumbleGamepad(gamepad, low_frequency_rumble, high_frequency_rumble, duration_ms)
    @ccall libsdl3.SDL_RumbleGamepad(gamepad::Ptr{SDL_Gamepad}, low_frequency_rumble::Uint16, high_frequency_rumble::Uint16, duration_ms::Uint32)::Bool
end

function SDL_RumbleGamepadTriggers(gamepad, left_rumble, right_rumble, duration_ms)
    @ccall libsdl3.SDL_RumbleGamepadTriggers(gamepad::Ptr{SDL_Gamepad}, left_rumble::Uint16, right_rumble::Uint16, duration_ms::Uint32)::Bool
end

function SDL_SetGamepadLED(gamepad, red, green, blue)
    @ccall libsdl3.SDL_SetGamepadLED(gamepad::Ptr{SDL_Gamepad}, red::Uint8, green::Uint8, blue::Uint8)::Bool
end

function SDL_SendGamepadEffect(gamepad, data, size)
    @ccall libsdl3.SDL_SendGamepadEffect(gamepad::Ptr{SDL_Gamepad}, data::Ptr{Cvoid}, size::Cint)::Bool
end

function SDL_CloseGamepad(gamepad)
    @ccall libsdl3.SDL_CloseGamepad(gamepad::Ptr{SDL_Gamepad})::Cvoid
end

function SDL_GetGamepadAppleSFSymbolsNameForButton(gamepad, button)
    @ccall libsdl3.SDL_GetGamepadAppleSFSymbolsNameForButton(gamepad::Ptr{SDL_Gamepad}, button::SDL_GamepadButton)::Ptr{Cchar}
end

function SDL_GetGamepadAppleSFSymbolsNameForAxis(gamepad, axis)
    @ccall libsdl3.SDL_GetGamepadAppleSFSymbolsNameForAxis(gamepad::Ptr{SDL_Gamepad}, axis::SDL_GamepadAxis)::Ptr{Cchar}
end

mutable struct SDL_GPUDevice end

mutable struct SDL_GPUBuffer end

mutable struct SDL_GPUTransferBuffer end

mutable struct SDL_GPUTexture end

mutable struct SDL_GPUSampler end

mutable struct SDL_GPUShader end

mutable struct SDL_GPUComputePipeline end

mutable struct SDL_GPUGraphicsPipeline end

mutable struct SDL_GPUCommandBuffer end

mutable struct SDL_GPURenderPass end

mutable struct SDL_GPUComputePass end

mutable struct SDL_GPUCopyPass end

mutable struct SDL_GPUFence end

const SDL_GPUPrimitiveType = UInt32
const SDL_GPU_PRIMITIVETYPE_TRIANGLELIST = 0 % UInt32
const SDL_GPU_PRIMITIVETYPE_TRIANGLESTRIP = 1 % UInt32
const SDL_GPU_PRIMITIVETYPE_LINELIST = 2 % UInt32
const SDL_GPU_PRIMITIVETYPE_LINESTRIP = 3 % UInt32
const SDL_GPU_PRIMITIVETYPE_POINTLIST = 4 % UInt32

const SDL_GPULoadOp = UInt32
const SDL_GPU_LOADOP_LOAD = 0 % UInt32
const SDL_GPU_LOADOP_CLEAR = 1 % UInt32
const SDL_GPU_LOADOP_DONT_CARE = 2 % UInt32

const SDL_GPUStoreOp = UInt32
const SDL_GPU_STOREOP_STORE = 0 % UInt32
const SDL_GPU_STOREOP_DONT_CARE = 1 % UInt32
const SDL_GPU_STOREOP_RESOLVE = 2 % UInt32
const SDL_GPU_STOREOP_RESOLVE_AND_STORE = 3 % UInt32

const SDL_GPUIndexElementSize = UInt32
const SDL_GPU_INDEXELEMENTSIZE_16BIT = 0 % UInt32
const SDL_GPU_INDEXELEMENTSIZE_32BIT = 1 % UInt32

const SDL_GPUTextureFormat = UInt32
const SDL_GPU_TEXTUREFORMAT_INVALID = 0 % UInt32
const SDL_GPU_TEXTUREFORMAT_A8_UNORM = 1 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8_UNORM = 2 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8_UNORM = 3 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UNORM = 4 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16_UNORM = 5 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16_UNORM = 6 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16B16A16_UNORM = 7 % UInt32
const SDL_GPU_TEXTUREFORMAT_R10G10B10A2_UNORM = 8 % UInt32
const SDL_GPU_TEXTUREFORMAT_B5G6R5_UNORM = 9 % UInt32
const SDL_GPU_TEXTUREFORMAT_B5G5R5A1_UNORM = 10 % UInt32
const SDL_GPU_TEXTUREFORMAT_B4G4R4A4_UNORM = 11 % UInt32
const SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM = 12 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC1_RGBA_UNORM = 13 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC2_RGBA_UNORM = 14 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC3_RGBA_UNORM = 15 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC4_R_UNORM = 16 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC5_RG_UNORM = 17 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC7_RGBA_UNORM = 18 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC6H_RGB_FLOAT = 19 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC6H_RGB_UFLOAT = 20 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8_SNORM = 21 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8_SNORM = 22 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8B8A8_SNORM = 23 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16_SNORM = 24 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16_SNORM = 25 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16B16A16_SNORM = 26 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16_FLOAT = 27 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16_FLOAT = 28 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT = 29 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32_FLOAT = 30 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32G32_FLOAT = 31 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32G32B32A32_FLOAT = 32 % UInt32
const SDL_GPU_TEXTUREFORMAT_R11G11B10_UFLOAT = 33 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8_UINT = 34 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8_UINT = 35 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UINT = 36 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16_UINT = 37 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16_UINT = 38 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16B16A16_UINT = 39 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32_UINT = 40 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32G32_UINT = 41 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32G32B32A32_UINT = 42 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8_INT = 43 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8_INT = 44 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8B8A8_INT = 45 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16_INT = 46 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16_INT = 47 % UInt32
const SDL_GPU_TEXTUREFORMAT_R16G16B16A16_INT = 48 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32_INT = 49 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32G32_INT = 50 % UInt32
const SDL_GPU_TEXTUREFORMAT_R32G32B32A32_INT = 51 % UInt32
const SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UNORM_SRGB = 52 % UInt32
const SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM_SRGB = 53 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC1_RGBA_UNORM_SRGB = 54 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC2_RGBA_UNORM_SRGB = 55 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC3_RGBA_UNORM_SRGB = 56 % UInt32
const SDL_GPU_TEXTUREFORMAT_BC7_RGBA_UNORM_SRGB = 57 % UInt32
const SDL_GPU_TEXTUREFORMAT_D16_UNORM = 58 % UInt32
const SDL_GPU_TEXTUREFORMAT_D24_UNORM = 59 % UInt32
const SDL_GPU_TEXTUREFORMAT_D32_FLOAT = 60 % UInt32
const SDL_GPU_TEXTUREFORMAT_D24_UNORM_S8_UINT = 61 % UInt32
const SDL_GPU_TEXTUREFORMAT_D32_FLOAT_S8_UINT = 62 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_4x4_UNORM = 63 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_5x4_UNORM = 64 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_5x5_UNORM = 65 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_6x5_UNORM = 66 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_6x6_UNORM = 67 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x5_UNORM = 68 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x6_UNORM = 69 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x8_UNORM = 70 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x5_UNORM = 71 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x6_UNORM = 72 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x8_UNORM = 73 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x10_UNORM = 74 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_12x10_UNORM = 75 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_12x12_UNORM = 76 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_4x4_UNORM_SRGB = 77 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_5x4_UNORM_SRGB = 78 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_5x5_UNORM_SRGB = 79 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_6x5_UNORM_SRGB = 80 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_6x6_UNORM_SRGB = 81 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x5_UNORM_SRGB = 82 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x6_UNORM_SRGB = 83 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x8_UNORM_SRGB = 84 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x5_UNORM_SRGB = 85 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x6_UNORM_SRGB = 86 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x8_UNORM_SRGB = 87 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x10_UNORM_SRGB = 88 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_12x10_UNORM_SRGB = 89 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_12x12_UNORM_SRGB = 90 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_4x4_FLOAT = 91 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_5x4_FLOAT = 92 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_5x5_FLOAT = 93 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_6x5_FLOAT = 94 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_6x6_FLOAT = 95 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x5_FLOAT = 96 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x6_FLOAT = 97 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_8x8_FLOAT = 98 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x5_FLOAT = 99 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x6_FLOAT = 100 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x8_FLOAT = 101 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_10x10_FLOAT = 102 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_12x10_FLOAT = 103 % UInt32
const SDL_GPU_TEXTUREFORMAT_ASTC_12x12_FLOAT = 104 % UInt32

const SDL_GPUTextureUsageFlags = Uint32

const SDL_GPUTextureType = UInt32
const SDL_GPU_TEXTURETYPE_2D = 0 % UInt32
const SDL_GPU_TEXTURETYPE_2D_ARRAY = 1 % UInt32
const SDL_GPU_TEXTURETYPE_3D = 2 % UInt32
const SDL_GPU_TEXTURETYPE_CUBE = 3 % UInt32
const SDL_GPU_TEXTURETYPE_CUBE_ARRAY = 4 % UInt32

const SDL_GPUSampleCount = UInt32
const SDL_GPU_SAMPLECOUNT_1 = 0 % UInt32
const SDL_GPU_SAMPLECOUNT_2 = 1 % UInt32
const SDL_GPU_SAMPLECOUNT_4 = 2 % UInt32
const SDL_GPU_SAMPLECOUNT_8 = 3 % UInt32

const SDL_GPUCubeMapFace = UInt32
const SDL_GPU_CUBEMAPFACE_POSITIVEX = 0 % UInt32
const SDL_GPU_CUBEMAPFACE_NEGATIVEX = 1 % UInt32
const SDL_GPU_CUBEMAPFACE_POSITIVEY = 2 % UInt32
const SDL_GPU_CUBEMAPFACE_NEGATIVEY = 3 % UInt32
const SDL_GPU_CUBEMAPFACE_POSITIVEZ = 4 % UInt32
const SDL_GPU_CUBEMAPFACE_NEGATIVEZ = 5 % UInt32

const SDL_GPUBufferUsageFlags = Uint32

const SDL_GPUTransferBufferUsage = UInt32
const SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD = 0 % UInt32
const SDL_GPU_TRANSFERBUFFERUSAGE_DOWNLOAD = 1 % UInt32

const SDL_GPUShaderStage = UInt32
const SDL_GPU_SHADERSTAGE_VERTEX = 0 % UInt32
const SDL_GPU_SHADERSTAGE_FRAGMENT = 1 % UInt32

const SDL_GPUShaderFormat = Uint32

const SDL_GPUVertexElementFormat = UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_INVALID = 0 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_INT = 1 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_INT2 = 2 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_INT3 = 3 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_INT4 = 4 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UINT = 5 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UINT2 = 6 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UINT3 = 7 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UINT4 = 8 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_FLOAT = 9 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_FLOAT2 = 10 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_FLOAT3 = 11 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_FLOAT4 = 12 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_BYTE2 = 13 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_BYTE4 = 14 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UBYTE2 = 15 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UBYTE4 = 16 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_BYTE2_NORM = 17 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_BYTE4_NORM = 18 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UBYTE2_NORM = 19 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_UBYTE4_NORM = 20 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_SHORT2 = 21 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_SHORT4 = 22 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_USHORT2 = 23 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_USHORT4 = 24 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_SHORT2_NORM = 25 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_SHORT4_NORM = 26 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_USHORT2_NORM = 27 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_USHORT4_NORM = 28 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_HALF2 = 29 % UInt32
const SDL_GPU_VERTEXELEMENTFORMAT_HALF4 = 30 % UInt32

const SDL_GPUVertexInputRate = UInt32
const SDL_GPU_VERTEXINPUTRATE_VERTEX = 0 % UInt32
const SDL_GPU_VERTEXINPUTRATE_INSTANCE = 1 % UInt32

const SDL_GPUFillMode = UInt32
const SDL_GPU_FILLMODE_FILL = 0 % UInt32
const SDL_GPU_FILLMODE_LINE = 1 % UInt32

const SDL_GPUCullMode = UInt32
const SDL_GPU_CULLMODE_NONE = 0 % UInt32
const SDL_GPU_CULLMODE_FRONT = 1 % UInt32
const SDL_GPU_CULLMODE_BACK = 2 % UInt32

const SDL_GPUFrontFace = UInt32
const SDL_GPU_FRONTFACE_COUNTER_CLOCKWISE = 0 % UInt32
const SDL_GPU_FRONTFACE_CLOCKWISE = 1 % UInt32

const SDL_GPUCompareOp = UInt32
const SDL_GPU_COMPAREOP_INVALID = 0 % UInt32
const SDL_GPU_COMPAREOP_NEVER = 1 % UInt32
const SDL_GPU_COMPAREOP_LESS = 2 % UInt32
const SDL_GPU_COMPAREOP_EQUAL = 3 % UInt32
const SDL_GPU_COMPAREOP_LESS_OR_EQUAL = 4 % UInt32
const SDL_GPU_COMPAREOP_GREATER = 5 % UInt32
const SDL_GPU_COMPAREOP_NOT_EQUAL = 6 % UInt32
const SDL_GPU_COMPAREOP_GREATER_OR_EQUAL = 7 % UInt32
const SDL_GPU_COMPAREOP_ALWAYS = 8 % UInt32

const SDL_GPUStencilOp = UInt32
const SDL_GPU_STENCILOP_INVALID = 0 % UInt32
const SDL_GPU_STENCILOP_KEEP = 1 % UInt32
const SDL_GPU_STENCILOP_ZERO = 2 % UInt32
const SDL_GPU_STENCILOP_REPLACE = 3 % UInt32
const SDL_GPU_STENCILOP_INCREMENT_AND_CLAMP = 4 % UInt32
const SDL_GPU_STENCILOP_DECREMENT_AND_CLAMP = 5 % UInt32
const SDL_GPU_STENCILOP_INVERT = 6 % UInt32
const SDL_GPU_STENCILOP_INCREMENT_AND_WRAP = 7 % UInt32
const SDL_GPU_STENCILOP_DECREMENT_AND_WRAP = 8 % UInt32

const SDL_GPUBlendOp = UInt32
const SDL_GPU_BLENDOP_INVALID = 0 % UInt32
const SDL_GPU_BLENDOP_ADD = 1 % UInt32
const SDL_GPU_BLENDOP_SUBTRACT = 2 % UInt32
const SDL_GPU_BLENDOP_REVERSE_SUBTRACT = 3 % UInt32
const SDL_GPU_BLENDOP_MIN = 4 % UInt32
const SDL_GPU_BLENDOP_MAX = 5 % UInt32

const SDL_GPUBlendFactor = UInt32
const SDL_GPU_BLENDFACTOR_INVALID = 0 % UInt32
const SDL_GPU_BLENDFACTOR_ZERO = 1 % UInt32
const SDL_GPU_BLENDFACTOR_ONE = 2 % UInt32
const SDL_GPU_BLENDFACTOR_SRC_COLOR = 3 % UInt32
const SDL_GPU_BLENDFACTOR_ONE_MINUS_SRC_COLOR = 4 % UInt32
const SDL_GPU_BLENDFACTOR_DST_COLOR = 5 % UInt32
const SDL_GPU_BLENDFACTOR_ONE_MINUS_DST_COLOR = 6 % UInt32
const SDL_GPU_BLENDFACTOR_SRC_ALPHA = 7 % UInt32
const SDL_GPU_BLENDFACTOR_ONE_MINUS_SRC_ALPHA = 8 % UInt32
const SDL_GPU_BLENDFACTOR_DST_ALPHA = 9 % UInt32
const SDL_GPU_BLENDFACTOR_ONE_MINUS_DST_ALPHA = 10 % UInt32
const SDL_GPU_BLENDFACTOR_CONSTANT_COLOR = 11 % UInt32
const SDL_GPU_BLENDFACTOR_ONE_MINUS_CONSTANT_COLOR = 12 % UInt32
const SDL_GPU_BLENDFACTOR_SRC_ALPHA_SATURATE = 13 % UInt32

const SDL_GPUColorComponentFlags = Uint8

const SDL_GPUFilter = UInt32
const SDL_GPU_FILTER_NEAREST = 0 % UInt32
const SDL_GPU_FILTER_LINEAR = 1 % UInt32

const SDL_GPUSamplerMipmapMode = UInt32
const SDL_GPU_SAMPLERMIPMAPMODE_NEAREST = 0 % UInt32
const SDL_GPU_SAMPLERMIPMAPMODE_LINEAR = 1 % UInt32

const SDL_GPUSamplerAddressMode = UInt32
const SDL_GPU_SAMPLERADDRESSMODE_REPEAT = 0 % UInt32
const SDL_GPU_SAMPLERADDRESSMODE_MIRRORED_REPEAT = 1 % UInt32
const SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE = 2 % UInt32

const SDL_GPUPresentMode = UInt32
const SDL_GPU_PRESENTMODE_VSYNC = 0 % UInt32
const SDL_GPU_PRESENTMODE_IMMEDIATE = 1 % UInt32
const SDL_GPU_PRESENTMODE_MAILBOX = 2 % UInt32

const SDL_GPUSwapchainComposition = UInt32
const SDL_GPU_SWAPCHAINCOMPOSITION_SDR = 0 % UInt32
const SDL_GPU_SWAPCHAINCOMPOSITION_SDR_LINEAR = 1 % UInt32
const SDL_GPU_SWAPCHAINCOMPOSITION_HDR_EXTENDED_LINEAR = 2 % UInt32
const SDL_GPU_SWAPCHAINCOMPOSITION_HDR10_ST2084 = 3 % UInt32

struct SDL_GPUViewport
    x::Cfloat
    y::Cfloat
    w::Cfloat
    h::Cfloat
    min_depth::Cfloat
    max_depth::Cfloat
end

struct SDL_GPUTextureTransferInfo
    transfer_buffer::Ptr{SDL_GPUTransferBuffer}
    offset::Uint32
    pixels_per_row::Uint32
    rows_per_layer::Uint32
end

struct SDL_GPUTransferBufferLocation
    transfer_buffer::Ptr{SDL_GPUTransferBuffer}
    offset::Uint32
end

struct SDL_GPUTextureLocation
    texture::Ptr{SDL_GPUTexture}
    mip_level::Uint32
    layer::Uint32
    x::Uint32
    y::Uint32
    z::Uint32
end

struct SDL_GPUTextureRegion
    texture::Ptr{SDL_GPUTexture}
    mip_level::Uint32
    layer::Uint32
    x::Uint32
    y::Uint32
    z::Uint32
    w::Uint32
    h::Uint32
    d::Uint32
end

struct SDL_GPUBlitRegion
    texture::Ptr{SDL_GPUTexture}
    mip_level::Uint32
    layer_or_depth_plane::Uint32
    x::Uint32
    y::Uint32
    w::Uint32
    h::Uint32
end

struct SDL_GPUBufferLocation
    buffer::Ptr{SDL_GPUBuffer}
    offset::Uint32
end

struct SDL_GPUBufferRegion
    buffer::Ptr{SDL_GPUBuffer}
    offset::Uint32
    size::Uint32
end

struct SDL_GPUIndirectDrawCommand
    num_vertices::Uint32
    num_instances::Uint32
    first_vertex::Uint32
    first_instance::Uint32
end

struct SDL_GPUIndexedIndirectDrawCommand
    num_indices::Uint32
    num_instances::Uint32
    first_index::Uint32
    vertex_offset::Sint32
    first_instance::Uint32
end

struct SDL_GPUIndirectDispatchCommand
    groupcount_x::Uint32
    groupcount_y::Uint32
    groupcount_z::Uint32
end

struct SDL_GPUSamplerCreateInfo
    min_filter::SDL_GPUFilter
    mag_filter::SDL_GPUFilter
    mipmap_mode::SDL_GPUSamplerMipmapMode
    address_mode_u::SDL_GPUSamplerAddressMode
    address_mode_v::SDL_GPUSamplerAddressMode
    address_mode_w::SDL_GPUSamplerAddressMode
    mip_lod_bias::Cfloat
    max_anisotropy::Cfloat
    compare_op::SDL_GPUCompareOp
    min_lod::Cfloat
    max_lod::Cfloat
    enable_anisotropy::Bool
    enable_compare::Bool
    padding1::Uint8
    padding2::Uint8
    props::SDL_PropertiesID
end

struct SDL_GPUVertexBufferDescription
    slot::Uint32
    pitch::Uint32
    input_rate::SDL_GPUVertexInputRate
    instance_step_rate::Uint32
end

struct SDL_GPUVertexAttribute
    location::Uint32
    buffer_slot::Uint32
    format::SDL_GPUVertexElementFormat
    offset::Uint32
end

struct SDL_GPUVertexInputState
    vertex_buffer_descriptions::Ptr{SDL_GPUVertexBufferDescription}
    num_vertex_buffers::Uint32
    vertex_attributes::Ptr{SDL_GPUVertexAttribute}
    num_vertex_attributes::Uint32
end

struct SDL_GPUStencilOpState
    fail_op::SDL_GPUStencilOp
    pass_op::SDL_GPUStencilOp
    depth_fail_op::SDL_GPUStencilOp
    compare_op::SDL_GPUCompareOp
end

struct SDL_GPUColorTargetBlendState
    src_color_blendfactor::SDL_GPUBlendFactor
    dst_color_blendfactor::SDL_GPUBlendFactor
    color_blend_op::SDL_GPUBlendOp
    src_alpha_blendfactor::SDL_GPUBlendFactor
    dst_alpha_blendfactor::SDL_GPUBlendFactor
    alpha_blend_op::SDL_GPUBlendOp
    color_write_mask::SDL_GPUColorComponentFlags
    enable_blend::Bool
    enable_color_write_mask::Bool
    padding1::Uint8
    padding2::Uint8
end

struct SDL_GPUShaderCreateInfo
    code_size::Csize_t
    code::Ptr{Uint8}
    entrypoint::Ptr{Cchar}
    format::SDL_GPUShaderFormat
    stage::SDL_GPUShaderStage
    num_samplers::Uint32
    num_storage_textures::Uint32
    num_storage_buffers::Uint32
    num_uniform_buffers::Uint32
    props::SDL_PropertiesID
end

struct SDL_GPUTextureCreateInfo
    type::SDL_GPUTextureType
    format::SDL_GPUTextureFormat
    usage::SDL_GPUTextureUsageFlags
    width::Uint32
    height::Uint32
    layer_count_or_depth::Uint32
    num_levels::Uint32
    sample_count::SDL_GPUSampleCount
    props::SDL_PropertiesID
end

struct SDL_GPUBufferCreateInfo
    usage::SDL_GPUBufferUsageFlags
    size::Uint32
    props::SDL_PropertiesID
end

struct SDL_GPUTransferBufferCreateInfo
    usage::SDL_GPUTransferBufferUsage
    size::Uint32
    props::SDL_PropertiesID
end

struct SDL_GPURasterizerState
    fill_mode::SDL_GPUFillMode
    cull_mode::SDL_GPUCullMode
    front_face::SDL_GPUFrontFace
    depth_bias_constant_factor::Cfloat
    depth_bias_clamp::Cfloat
    depth_bias_slope_factor::Cfloat
    enable_depth_bias::Bool
    enable_depth_clip::Bool
    padding1::Uint8
    padding2::Uint8
end

struct SDL_GPUMultisampleState
    sample_count::SDL_GPUSampleCount
    sample_mask::Uint32
    enable_mask::Bool
    enable_alpha_to_coverage::Bool
    padding2::Uint8
    padding3::Uint8
end

struct SDL_GPUDepthStencilState
    compare_op::SDL_GPUCompareOp
    back_stencil_state::SDL_GPUStencilOpState
    front_stencil_state::SDL_GPUStencilOpState
    compare_mask::Uint8
    write_mask::Uint8
    enable_depth_test::Bool
    enable_depth_write::Bool
    enable_stencil_test::Bool
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
end

struct SDL_GPUColorTargetDescription
    format::SDL_GPUTextureFormat
    blend_state::SDL_GPUColorTargetBlendState
end

struct SDL_GPUGraphicsPipelineTargetInfo
    color_target_descriptions::Ptr{SDL_GPUColorTargetDescription}
    num_color_targets::Uint32
    depth_stencil_format::SDL_GPUTextureFormat
    has_depth_stencil_target::Bool
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
end

struct SDL_GPUGraphicsPipelineCreateInfo
    vertex_shader::Ptr{SDL_GPUShader}
    fragment_shader::Ptr{SDL_GPUShader}
    vertex_input_state::SDL_GPUVertexInputState
    primitive_type::SDL_GPUPrimitiveType
    rasterizer_state::SDL_GPURasterizerState
    multisample_state::SDL_GPUMultisampleState
    depth_stencil_state::SDL_GPUDepthStencilState
    target_info::SDL_GPUGraphicsPipelineTargetInfo
    props::SDL_PropertiesID
end

struct SDL_GPUComputePipelineCreateInfo
    code_size::Csize_t
    code::Ptr{Uint8}
    entrypoint::Ptr{Cchar}
    format::SDL_GPUShaderFormat
    num_samplers::Uint32
    num_readonly_storage_textures::Uint32
    num_readonly_storage_buffers::Uint32
    num_readwrite_storage_textures::Uint32
    num_readwrite_storage_buffers::Uint32
    num_uniform_buffers::Uint32
    threadcount_x::Uint32
    threadcount_y::Uint32
    threadcount_z::Uint32
    props::SDL_PropertiesID
end

struct SDL_FColor
    r::Cfloat
    g::Cfloat
    b::Cfloat
    a::Cfloat
end

struct SDL_GPUColorTargetInfo
    texture::Ptr{SDL_GPUTexture}
    mip_level::Uint32
    layer_or_depth_plane::Uint32
    clear_color::SDL_FColor
    load_op::SDL_GPULoadOp
    store_op::SDL_GPUStoreOp
    resolve_texture::Ptr{SDL_GPUTexture}
    resolve_mip_level::Uint32
    resolve_layer::Uint32
    cycle::Bool
    cycle_resolve_texture::Bool
    padding1::Uint8
    padding2::Uint8
end

struct SDL_GPUDepthStencilTargetInfo
    texture::Ptr{SDL_GPUTexture}
    clear_depth::Cfloat
    load_op::SDL_GPULoadOp
    store_op::SDL_GPUStoreOp
    stencil_load_op::SDL_GPULoadOp
    stencil_store_op::SDL_GPUStoreOp
    cycle::Bool
    clear_stencil::Uint8
    mip_level::Uint8
    layer::Uint8
end

const SDL_FlipMode = UInt32
const SDL_FLIP_NONE = 0 % UInt32
const SDL_FLIP_HORIZONTAL = 1 % UInt32
const SDL_FLIP_VERTICAL = 2 % UInt32
const SDL_FLIP_HORIZONTAL_AND_VERTICAL = 3 % UInt32

struct SDL_GPUBlitInfo
    source::SDL_GPUBlitRegion
    destination::SDL_GPUBlitRegion
    load_op::SDL_GPULoadOp
    clear_color::SDL_FColor
    flip_mode::SDL_FlipMode
    filter::SDL_GPUFilter
    cycle::Bool
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
end

struct SDL_GPUBufferBinding
    buffer::Ptr{SDL_GPUBuffer}
    offset::Uint32
end

struct SDL_GPUTextureSamplerBinding
    texture::Ptr{SDL_GPUTexture}
    sampler::Ptr{SDL_GPUSampler}
end

struct SDL_GPUStorageBufferReadWriteBinding
    buffer::Ptr{SDL_GPUBuffer}
    cycle::Bool
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
end

struct SDL_GPUStorageTextureReadWriteBinding
    texture::Ptr{SDL_GPUTexture}
    mip_level::Uint32
    layer::Uint32
    cycle::Bool
    padding1::Uint8
    padding2::Uint8
    padding3::Uint8
end

function SDL_GPUSupportsShaderFormats(format_flags, name)
    @ccall libsdl3.SDL_GPUSupportsShaderFormats(format_flags::SDL_GPUShaderFormat, name::Ptr{Cchar})::Bool
end

function SDL_GPUSupportsProperties(props)
    @ccall libsdl3.SDL_GPUSupportsProperties(props::SDL_PropertiesID)::Bool
end

function SDL_CreateGPUDevice(format_flags, debug_mode, name)
    @ccall libsdl3.SDL_CreateGPUDevice(format_flags::SDL_GPUShaderFormat, debug_mode::Bool, name::Ptr{Cchar})::Ptr{SDL_GPUDevice}
end

function SDL_CreateGPUDeviceWithProperties(props)
    @ccall libsdl3.SDL_CreateGPUDeviceWithProperties(props::SDL_PropertiesID)::Ptr{SDL_GPUDevice}
end

struct SDL_GPUVulkanOptions
    vulkan_api_version::Uint32
    feature_list::Ptr{Cvoid}
    vulkan_10_physical_device_features::Ptr{Cvoid}
    device_extension_count::Uint32
    device_extension_names::Ptr{Ptr{Cchar}}
    instance_extension_count::Uint32
    instance_extension_names::Ptr{Ptr{Cchar}}
end

function SDL_DestroyGPUDevice(device)
    @ccall libsdl3.SDL_DestroyGPUDevice(device::Ptr{SDL_GPUDevice})::Cvoid
end

function SDL_GetNumGPUDrivers()
    @ccall libsdl3.SDL_GetNumGPUDrivers()::Cint
end

function SDL_GetGPUDriver(index)
    @ccall libsdl3.SDL_GetGPUDriver(index::Cint)::Ptr{Cchar}
end

function SDL_GetGPUDeviceDriver(device)
    @ccall libsdl3.SDL_GetGPUDeviceDriver(device::Ptr{SDL_GPUDevice})::Ptr{Cchar}
end

function SDL_GetGPUShaderFormats(device)
    @ccall libsdl3.SDL_GetGPUShaderFormats(device::Ptr{SDL_GPUDevice})::SDL_GPUShaderFormat
end

function SDL_GetGPUDeviceProperties(device)
    @ccall libsdl3.SDL_GetGPUDeviceProperties(device::Ptr{SDL_GPUDevice})::SDL_PropertiesID
end

function SDL_CreateGPUComputePipeline(device, createinfo)
    @ccall libsdl3.SDL_CreateGPUComputePipeline(device::Ptr{SDL_GPUDevice}, createinfo::Ptr{SDL_GPUComputePipelineCreateInfo})::Ptr{SDL_GPUComputePipeline}
end

function SDL_CreateGPUGraphicsPipeline(device, createinfo)
    @ccall libsdl3.SDL_CreateGPUGraphicsPipeline(device::Ptr{SDL_GPUDevice}, createinfo::Ptr{SDL_GPUGraphicsPipelineCreateInfo})::Ptr{SDL_GPUGraphicsPipeline}
end

function SDL_CreateGPUSampler(device, createinfo)
    @ccall libsdl3.SDL_CreateGPUSampler(device::Ptr{SDL_GPUDevice}, createinfo::Ptr{SDL_GPUSamplerCreateInfo})::Ptr{SDL_GPUSampler}
end

function SDL_CreateGPUShader(device, createinfo)
    @ccall libsdl3.SDL_CreateGPUShader(device::Ptr{SDL_GPUDevice}, createinfo::Ptr{SDL_GPUShaderCreateInfo})::Ptr{SDL_GPUShader}
end

function SDL_CreateGPUTexture(device, createinfo)
    @ccall libsdl3.SDL_CreateGPUTexture(device::Ptr{SDL_GPUDevice}, createinfo::Ptr{SDL_GPUTextureCreateInfo})::Ptr{SDL_GPUTexture}
end

function SDL_CreateGPUBuffer(device, createinfo)
    @ccall libsdl3.SDL_CreateGPUBuffer(device::Ptr{SDL_GPUDevice}, createinfo::Ptr{SDL_GPUBufferCreateInfo})::Ptr{SDL_GPUBuffer}
end

function SDL_CreateGPUTransferBuffer(device, createinfo)
    @ccall libsdl3.SDL_CreateGPUTransferBuffer(device::Ptr{SDL_GPUDevice}, createinfo::Ptr{SDL_GPUTransferBufferCreateInfo})::Ptr{SDL_GPUTransferBuffer}
end

function SDL_SetGPUBufferName(device, buffer, text)
    @ccall libsdl3.SDL_SetGPUBufferName(device::Ptr{SDL_GPUDevice}, buffer::Ptr{SDL_GPUBuffer}, text::Ptr{Cchar})::Cvoid
end

function SDL_SetGPUTextureName(device, texture, text)
    @ccall libsdl3.SDL_SetGPUTextureName(device::Ptr{SDL_GPUDevice}, texture::Ptr{SDL_GPUTexture}, text::Ptr{Cchar})::Cvoid
end

function SDL_InsertGPUDebugLabel(command_buffer, text)
    @ccall libsdl3.SDL_InsertGPUDebugLabel(command_buffer::Ptr{SDL_GPUCommandBuffer}, text::Ptr{Cchar})::Cvoid
end

function SDL_PushGPUDebugGroup(command_buffer, name)
    @ccall libsdl3.SDL_PushGPUDebugGroup(command_buffer::Ptr{SDL_GPUCommandBuffer}, name::Ptr{Cchar})::Cvoid
end

function SDL_PopGPUDebugGroup(command_buffer)
    @ccall libsdl3.SDL_PopGPUDebugGroup(command_buffer::Ptr{SDL_GPUCommandBuffer})::Cvoid
end

function SDL_ReleaseGPUTexture(device, texture)
    @ccall libsdl3.SDL_ReleaseGPUTexture(device::Ptr{SDL_GPUDevice}, texture::Ptr{SDL_GPUTexture})::Cvoid
end

function SDL_ReleaseGPUSampler(device, sampler)
    @ccall libsdl3.SDL_ReleaseGPUSampler(device::Ptr{SDL_GPUDevice}, sampler::Ptr{SDL_GPUSampler})::Cvoid
end

function SDL_ReleaseGPUBuffer(device, buffer)
    @ccall libsdl3.SDL_ReleaseGPUBuffer(device::Ptr{SDL_GPUDevice}, buffer::Ptr{SDL_GPUBuffer})::Cvoid
end

function SDL_ReleaseGPUTransferBuffer(device, transfer_buffer)
    @ccall libsdl3.SDL_ReleaseGPUTransferBuffer(device::Ptr{SDL_GPUDevice}, transfer_buffer::Ptr{SDL_GPUTransferBuffer})::Cvoid
end

function SDL_ReleaseGPUComputePipeline(device, compute_pipeline)
    @ccall libsdl3.SDL_ReleaseGPUComputePipeline(device::Ptr{SDL_GPUDevice}, compute_pipeline::Ptr{SDL_GPUComputePipeline})::Cvoid
end

function SDL_ReleaseGPUShader(device, shader)
    @ccall libsdl3.SDL_ReleaseGPUShader(device::Ptr{SDL_GPUDevice}, shader::Ptr{SDL_GPUShader})::Cvoid
end

function SDL_ReleaseGPUGraphicsPipeline(device, graphics_pipeline)
    @ccall libsdl3.SDL_ReleaseGPUGraphicsPipeline(device::Ptr{SDL_GPUDevice}, graphics_pipeline::Ptr{SDL_GPUGraphicsPipeline})::Cvoid
end

function SDL_AcquireGPUCommandBuffer(device)
    @ccall libsdl3.SDL_AcquireGPUCommandBuffer(device::Ptr{SDL_GPUDevice})::Ptr{SDL_GPUCommandBuffer}
end

function SDL_PushGPUVertexUniformData(command_buffer, slot_index, data, length)
    @ccall libsdl3.SDL_PushGPUVertexUniformData(command_buffer::Ptr{SDL_GPUCommandBuffer}, slot_index::Uint32, data::Ptr{Cvoid}, length::Uint32)::Cvoid
end

function SDL_PushGPUFragmentUniformData(command_buffer, slot_index, data, length)
    @ccall libsdl3.SDL_PushGPUFragmentUniformData(command_buffer::Ptr{SDL_GPUCommandBuffer}, slot_index::Uint32, data::Ptr{Cvoid}, length::Uint32)::Cvoid
end

function SDL_PushGPUComputeUniformData(command_buffer, slot_index, data, length)
    @ccall libsdl3.SDL_PushGPUComputeUniformData(command_buffer::Ptr{SDL_GPUCommandBuffer}, slot_index::Uint32, data::Ptr{Cvoid}, length::Uint32)::Cvoid
end

function SDL_BeginGPURenderPass(command_buffer, color_target_infos, num_color_targets, depth_stencil_target_info)
    @ccall libsdl3.SDL_BeginGPURenderPass(command_buffer::Ptr{SDL_GPUCommandBuffer}, color_target_infos::Ptr{SDL_GPUColorTargetInfo}, num_color_targets::Uint32, depth_stencil_target_info::Ptr{SDL_GPUDepthStencilTargetInfo})::Ptr{SDL_GPURenderPass}
end

function SDL_BindGPUGraphicsPipeline(render_pass, graphics_pipeline)
    @ccall libsdl3.SDL_BindGPUGraphicsPipeline(render_pass::Ptr{SDL_GPURenderPass}, graphics_pipeline::Ptr{SDL_GPUGraphicsPipeline})::Cvoid
end

function SDL_SetGPUViewport(render_pass, viewport)
    @ccall libsdl3.SDL_SetGPUViewport(render_pass::Ptr{SDL_GPURenderPass}, viewport::Ptr{SDL_GPUViewport})::Cvoid
end

struct SDL_Rect
    x::Cint
    y::Cint
    w::Cint
    h::Cint
end

function SDL_SetGPUScissor(render_pass, scissor)
    @ccall libsdl3.SDL_SetGPUScissor(render_pass::Ptr{SDL_GPURenderPass}, scissor::Ptr{SDL_Rect})::Cvoid
end

function SDL_SetGPUBlendConstants(render_pass, blend_constants)
    @ccall libsdl3.SDL_SetGPUBlendConstants(render_pass::Ptr{SDL_GPURenderPass}, blend_constants::SDL_FColor)::Cvoid
end

function SDL_SetGPUStencilReference(render_pass, reference)
    @ccall libsdl3.SDL_SetGPUStencilReference(render_pass::Ptr{SDL_GPURenderPass}, reference::Uint8)::Cvoid
end

function SDL_BindGPUVertexBuffers(render_pass, first_slot, bindings, num_bindings)
    @ccall libsdl3.SDL_BindGPUVertexBuffers(render_pass::Ptr{SDL_GPURenderPass}, first_slot::Uint32, bindings::Ptr{SDL_GPUBufferBinding}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUIndexBuffer(render_pass, binding, index_element_size)
    @ccall libsdl3.SDL_BindGPUIndexBuffer(render_pass::Ptr{SDL_GPURenderPass}, binding::Ptr{SDL_GPUBufferBinding}, index_element_size::SDL_GPUIndexElementSize)::Cvoid
end

function SDL_BindGPUVertexSamplers(render_pass, first_slot, texture_sampler_bindings, num_bindings)
    @ccall libsdl3.SDL_BindGPUVertexSamplers(render_pass::Ptr{SDL_GPURenderPass}, first_slot::Uint32, texture_sampler_bindings::Ptr{SDL_GPUTextureSamplerBinding}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUVertexStorageTextures(render_pass, first_slot, storage_textures, num_bindings)
    @ccall libsdl3.SDL_BindGPUVertexStorageTextures(render_pass::Ptr{SDL_GPURenderPass}, first_slot::Uint32, storage_textures::Ptr{Ptr{SDL_GPUTexture}}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUVertexStorageBuffers(render_pass, first_slot, storage_buffers, num_bindings)
    @ccall libsdl3.SDL_BindGPUVertexStorageBuffers(render_pass::Ptr{SDL_GPURenderPass}, first_slot::Uint32, storage_buffers::Ptr{Ptr{SDL_GPUBuffer}}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUFragmentSamplers(render_pass, first_slot, texture_sampler_bindings, num_bindings)
    @ccall libsdl3.SDL_BindGPUFragmentSamplers(render_pass::Ptr{SDL_GPURenderPass}, first_slot::Uint32, texture_sampler_bindings::Ptr{SDL_GPUTextureSamplerBinding}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUFragmentStorageTextures(render_pass, first_slot, storage_textures, num_bindings)
    @ccall libsdl3.SDL_BindGPUFragmentStorageTextures(render_pass::Ptr{SDL_GPURenderPass}, first_slot::Uint32, storage_textures::Ptr{Ptr{SDL_GPUTexture}}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUFragmentStorageBuffers(render_pass, first_slot, storage_buffers, num_bindings)
    @ccall libsdl3.SDL_BindGPUFragmentStorageBuffers(render_pass::Ptr{SDL_GPURenderPass}, first_slot::Uint32, storage_buffers::Ptr{Ptr{SDL_GPUBuffer}}, num_bindings::Uint32)::Cvoid
end

function SDL_DrawGPUIndexedPrimitives(render_pass, num_indices, num_instances, first_index, vertex_offset, first_instance)
    @ccall libsdl3.SDL_DrawGPUIndexedPrimitives(render_pass::Ptr{SDL_GPURenderPass}, num_indices::Uint32, num_instances::Uint32, first_index::Uint32, vertex_offset::Sint32, first_instance::Uint32)::Cvoid
end

function SDL_DrawGPUPrimitives(render_pass, num_vertices, num_instances, first_vertex, first_instance)
    @ccall libsdl3.SDL_DrawGPUPrimitives(render_pass::Ptr{SDL_GPURenderPass}, num_vertices::Uint32, num_instances::Uint32, first_vertex::Uint32, first_instance::Uint32)::Cvoid
end

function SDL_DrawGPUPrimitivesIndirect(render_pass, buffer, offset, draw_count)
    @ccall libsdl3.SDL_DrawGPUPrimitivesIndirect(render_pass::Ptr{SDL_GPURenderPass}, buffer::Ptr{SDL_GPUBuffer}, offset::Uint32, draw_count::Uint32)::Cvoid
end

function SDL_DrawGPUIndexedPrimitivesIndirect(render_pass, buffer, offset, draw_count)
    @ccall libsdl3.SDL_DrawGPUIndexedPrimitivesIndirect(render_pass::Ptr{SDL_GPURenderPass}, buffer::Ptr{SDL_GPUBuffer}, offset::Uint32, draw_count::Uint32)::Cvoid
end

function SDL_EndGPURenderPass(render_pass)
    @ccall libsdl3.SDL_EndGPURenderPass(render_pass::Ptr{SDL_GPURenderPass})::Cvoid
end

function SDL_BeginGPUComputePass(command_buffer, storage_texture_bindings, num_storage_texture_bindings, storage_buffer_bindings, num_storage_buffer_bindings)
    @ccall libsdl3.SDL_BeginGPUComputePass(command_buffer::Ptr{SDL_GPUCommandBuffer}, storage_texture_bindings::Ptr{SDL_GPUStorageTextureReadWriteBinding}, num_storage_texture_bindings::Uint32, storage_buffer_bindings::Ptr{SDL_GPUStorageBufferReadWriteBinding}, num_storage_buffer_bindings::Uint32)::Ptr{SDL_GPUComputePass}
end

function SDL_BindGPUComputePipeline(compute_pass, compute_pipeline)
    @ccall libsdl3.SDL_BindGPUComputePipeline(compute_pass::Ptr{SDL_GPUComputePass}, compute_pipeline::Ptr{SDL_GPUComputePipeline})::Cvoid
end

function SDL_BindGPUComputeSamplers(compute_pass, first_slot, texture_sampler_bindings, num_bindings)
    @ccall libsdl3.SDL_BindGPUComputeSamplers(compute_pass::Ptr{SDL_GPUComputePass}, first_slot::Uint32, texture_sampler_bindings::Ptr{SDL_GPUTextureSamplerBinding}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUComputeStorageTextures(compute_pass, first_slot, storage_textures, num_bindings)
    @ccall libsdl3.SDL_BindGPUComputeStorageTextures(compute_pass::Ptr{SDL_GPUComputePass}, first_slot::Uint32, storage_textures::Ptr{Ptr{SDL_GPUTexture}}, num_bindings::Uint32)::Cvoid
end

function SDL_BindGPUComputeStorageBuffers(compute_pass, first_slot, storage_buffers, num_bindings)
    @ccall libsdl3.SDL_BindGPUComputeStorageBuffers(compute_pass::Ptr{SDL_GPUComputePass}, first_slot::Uint32, storage_buffers::Ptr{Ptr{SDL_GPUBuffer}}, num_bindings::Uint32)::Cvoid
end

function SDL_DispatchGPUCompute(compute_pass, groupcount_x, groupcount_y, groupcount_z)
    @ccall libsdl3.SDL_DispatchGPUCompute(compute_pass::Ptr{SDL_GPUComputePass}, groupcount_x::Uint32, groupcount_y::Uint32, groupcount_z::Uint32)::Cvoid
end

function SDL_DispatchGPUComputeIndirect(compute_pass, buffer, offset)
    @ccall libsdl3.SDL_DispatchGPUComputeIndirect(compute_pass::Ptr{SDL_GPUComputePass}, buffer::Ptr{SDL_GPUBuffer}, offset::Uint32)::Cvoid
end

function SDL_EndGPUComputePass(compute_pass)
    @ccall libsdl3.SDL_EndGPUComputePass(compute_pass::Ptr{SDL_GPUComputePass})::Cvoid
end

function SDL_MapGPUTransferBuffer(device, transfer_buffer, cycle)
    @ccall libsdl3.SDL_MapGPUTransferBuffer(device::Ptr{SDL_GPUDevice}, transfer_buffer::Ptr{SDL_GPUTransferBuffer}, cycle::Bool)::Ptr{Cvoid}
end

function SDL_UnmapGPUTransferBuffer(device, transfer_buffer)
    @ccall libsdl3.SDL_UnmapGPUTransferBuffer(device::Ptr{SDL_GPUDevice}, transfer_buffer::Ptr{SDL_GPUTransferBuffer})::Cvoid
end

function SDL_BeginGPUCopyPass(command_buffer)
    @ccall libsdl3.SDL_BeginGPUCopyPass(command_buffer::Ptr{SDL_GPUCommandBuffer})::Ptr{SDL_GPUCopyPass}
end

function SDL_UploadToGPUTexture(copy_pass, source, destination, cycle)
    @ccall libsdl3.SDL_UploadToGPUTexture(copy_pass::Ptr{SDL_GPUCopyPass}, source::Ptr{SDL_GPUTextureTransferInfo}, destination::Ptr{SDL_GPUTextureRegion}, cycle::Bool)::Cvoid
end

function SDL_UploadToGPUBuffer(copy_pass, source, destination, cycle)
    @ccall libsdl3.SDL_UploadToGPUBuffer(copy_pass::Ptr{SDL_GPUCopyPass}, source::Ptr{SDL_GPUTransferBufferLocation}, destination::Ptr{SDL_GPUBufferRegion}, cycle::Bool)::Cvoid
end

function SDL_CopyGPUTextureToTexture(copy_pass, source, destination, w, h, d, cycle)
    @ccall libsdl3.SDL_CopyGPUTextureToTexture(copy_pass::Ptr{SDL_GPUCopyPass}, source::Ptr{SDL_GPUTextureLocation}, destination::Ptr{SDL_GPUTextureLocation}, w::Uint32, h::Uint32, d::Uint32, cycle::Bool)::Cvoid
end

function SDL_CopyGPUBufferToBuffer(copy_pass, source, destination, size, cycle)
    @ccall libsdl3.SDL_CopyGPUBufferToBuffer(copy_pass::Ptr{SDL_GPUCopyPass}, source::Ptr{SDL_GPUBufferLocation}, destination::Ptr{SDL_GPUBufferLocation}, size::Uint32, cycle::Bool)::Cvoid
end

function SDL_DownloadFromGPUTexture(copy_pass, source, destination)
    @ccall libsdl3.SDL_DownloadFromGPUTexture(copy_pass::Ptr{SDL_GPUCopyPass}, source::Ptr{SDL_GPUTextureRegion}, destination::Ptr{SDL_GPUTextureTransferInfo})::Cvoid
end

function SDL_DownloadFromGPUBuffer(copy_pass, source, destination)
    @ccall libsdl3.SDL_DownloadFromGPUBuffer(copy_pass::Ptr{SDL_GPUCopyPass}, source::Ptr{SDL_GPUBufferRegion}, destination::Ptr{SDL_GPUTransferBufferLocation})::Cvoid
end

function SDL_EndGPUCopyPass(copy_pass)
    @ccall libsdl3.SDL_EndGPUCopyPass(copy_pass::Ptr{SDL_GPUCopyPass})::Cvoid
end

function SDL_GenerateMipmapsForGPUTexture(command_buffer, texture)
    @ccall libsdl3.SDL_GenerateMipmapsForGPUTexture(command_buffer::Ptr{SDL_GPUCommandBuffer}, texture::Ptr{SDL_GPUTexture})::Cvoid
end

function SDL_BlitGPUTexture(command_buffer, info)
    @ccall libsdl3.SDL_BlitGPUTexture(command_buffer::Ptr{SDL_GPUCommandBuffer}, info::Ptr{SDL_GPUBlitInfo})::Cvoid
end

function SDL_WindowSupportsGPUSwapchainComposition(device, window, swapchain_composition)
    @ccall libsdl3.SDL_WindowSupportsGPUSwapchainComposition(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window}, swapchain_composition::SDL_GPUSwapchainComposition)::Bool
end

function SDL_WindowSupportsGPUPresentMode(device, window, present_mode)
    @ccall libsdl3.SDL_WindowSupportsGPUPresentMode(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window}, present_mode::SDL_GPUPresentMode)::Bool
end

function SDL_ClaimWindowForGPUDevice(device, window)
    @ccall libsdl3.SDL_ClaimWindowForGPUDevice(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window})::Bool
end

function SDL_ReleaseWindowFromGPUDevice(device, window)
    @ccall libsdl3.SDL_ReleaseWindowFromGPUDevice(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window})::Cvoid
end

function SDL_SetGPUSwapchainParameters(device, window, swapchain_composition, present_mode)
    @ccall libsdl3.SDL_SetGPUSwapchainParameters(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window}, swapchain_composition::SDL_GPUSwapchainComposition, present_mode::SDL_GPUPresentMode)::Bool
end

function SDL_SetGPUAllowedFramesInFlight(device, allowed_frames_in_flight)
    @ccall libsdl3.SDL_SetGPUAllowedFramesInFlight(device::Ptr{SDL_GPUDevice}, allowed_frames_in_flight::Uint32)::Bool
end

function SDL_GetGPUSwapchainTextureFormat(device, window)
    @ccall libsdl3.SDL_GetGPUSwapchainTextureFormat(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window})::SDL_GPUTextureFormat
end

function SDL_AcquireGPUSwapchainTexture(command_buffer, window, swapchain_texture, swapchain_texture_width, swapchain_texture_height)
    @ccall libsdl3.SDL_AcquireGPUSwapchainTexture(command_buffer::Ptr{SDL_GPUCommandBuffer}, window::Ptr{SDL_Window}, swapchain_texture::Ptr{Ptr{SDL_GPUTexture}}, swapchain_texture_width::Ptr{Uint32}, swapchain_texture_height::Ptr{Uint32})::Bool
end

function SDL_WaitForGPUSwapchain(device, window)
    @ccall libsdl3.SDL_WaitForGPUSwapchain(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window})::Bool
end

function SDL_WaitAndAcquireGPUSwapchainTexture(command_buffer, window, swapchain_texture, swapchain_texture_width, swapchain_texture_height)
    @ccall libsdl3.SDL_WaitAndAcquireGPUSwapchainTexture(command_buffer::Ptr{SDL_GPUCommandBuffer}, window::Ptr{SDL_Window}, swapchain_texture::Ptr{Ptr{SDL_GPUTexture}}, swapchain_texture_width::Ptr{Uint32}, swapchain_texture_height::Ptr{Uint32})::Bool
end

function SDL_SubmitGPUCommandBuffer(command_buffer)
    @ccall libsdl3.SDL_SubmitGPUCommandBuffer(command_buffer::Ptr{SDL_GPUCommandBuffer})::Bool
end

function SDL_SubmitGPUCommandBufferAndAcquireFence(command_buffer)
    @ccall libsdl3.SDL_SubmitGPUCommandBufferAndAcquireFence(command_buffer::Ptr{SDL_GPUCommandBuffer})::Ptr{SDL_GPUFence}
end

function SDL_CancelGPUCommandBuffer(command_buffer)
    @ccall libsdl3.SDL_CancelGPUCommandBuffer(command_buffer::Ptr{SDL_GPUCommandBuffer})::Bool
end

function SDL_WaitForGPUIdle(device)
    @ccall libsdl3.SDL_WaitForGPUIdle(device::Ptr{SDL_GPUDevice})::Bool
end

function SDL_WaitForGPUFences(device, wait_all, fences, num_fences)
    @ccall libsdl3.SDL_WaitForGPUFences(device::Ptr{SDL_GPUDevice}, wait_all::Bool, fences::Ptr{Ptr{SDL_GPUFence}}, num_fences::Uint32)::Bool
end

function SDL_QueryGPUFence(device, fence)
    @ccall libsdl3.SDL_QueryGPUFence(device::Ptr{SDL_GPUDevice}, fence::Ptr{SDL_GPUFence})::Bool
end

function SDL_ReleaseGPUFence(device, fence)
    @ccall libsdl3.SDL_ReleaseGPUFence(device::Ptr{SDL_GPUDevice}, fence::Ptr{SDL_GPUFence})::Cvoid
end

function SDL_GPUTextureFormatTexelBlockSize(format)
    @ccall libsdl3.SDL_GPUTextureFormatTexelBlockSize(format::SDL_GPUTextureFormat)::Uint32
end

function SDL_GPUTextureSupportsFormat(device, format, type, usage)
    @ccall libsdl3.SDL_GPUTextureSupportsFormat(device::Ptr{SDL_GPUDevice}, format::SDL_GPUTextureFormat, type::SDL_GPUTextureType, usage::SDL_GPUTextureUsageFlags)::Bool
end

function SDL_GPUTextureSupportsSampleCount(device, format, sample_count)
    @ccall libsdl3.SDL_GPUTextureSupportsSampleCount(device::Ptr{SDL_GPUDevice}, format::SDL_GPUTextureFormat, sample_count::SDL_GPUSampleCount)::Bool
end

function SDL_CalculateGPUTextureFormatSize(format, width, height, depth_or_layer_count)
    @ccall libsdl3.SDL_CalculateGPUTextureFormatSize(format::SDL_GPUTextureFormat, width::Uint32, height::Uint32, depth_or_layer_count::Uint32)::Uint32
end

function SDL_GetPixelFormatFromGPUTextureFormat(format)
    @ccall libsdl3.SDL_GetPixelFormatFromGPUTextureFormat(format::SDL_GPUTextureFormat)::SDL_PixelFormat
end

function SDL_GetGPUTextureFormatFromPixelFormat(format)
    @ccall libsdl3.SDL_GetGPUTextureFormatFromPixelFormat(format::SDL_PixelFormat)::SDL_GPUTextureFormat
end

function SDL_GUIDToString(guid, pszGUID, cbGUID)
    @ccall libsdl3.SDL_GUIDToString(guid::SDL_GUID, pszGUID::Ptr{Cchar}, cbGUID::Cint)::Cvoid
end

function SDL_StringToGUID(pchGUID)
    @ccall libsdl3.SDL_StringToGUID(pchGUID::Ptr{Cchar})::SDL_GUID
end

mutable struct SDL_Haptic end

const SDL_HapticEffectType = Uint16

const SDL_HapticDirectionType = Uint8

const SDL_HapticEffectID = Cint

struct SDL_HapticDirection
    type::SDL_HapticDirectionType
    dir::NTuple{3, Sint32}
end

struct SDL_HapticConstant
    type::SDL_HapticEffectType
    direction::SDL_HapticDirection
    length::Uint32
    delay::Uint16
    button::Uint16
    interval::Uint16
    level::Sint16
    attack_length::Uint16
    attack_level::Uint16
    fade_length::Uint16
    fade_level::Uint16
end

struct SDL_HapticPeriodic
    type::SDL_HapticEffectType
    direction::SDL_HapticDirection
    length::Uint32
    delay::Uint16
    button::Uint16
    interval::Uint16
    period::Uint16
    magnitude::Sint16
    offset::Sint16
    phase::Uint16
    attack_length::Uint16
    attack_level::Uint16
    fade_length::Uint16
    fade_level::Uint16
end

struct SDL_HapticCondition
    type::SDL_HapticEffectType
    direction::SDL_HapticDirection
    length::Uint32
    delay::Uint16
    button::Uint16
    interval::Uint16
    right_sat::NTuple{3, Uint16}
    left_sat::NTuple{3, Uint16}
    right_coeff::NTuple{3, Sint16}
    left_coeff::NTuple{3, Sint16}
    deadband::NTuple{3, Uint16}
    center::NTuple{3, Sint16}
end

struct SDL_HapticRamp
    type::SDL_HapticEffectType
    direction::SDL_HapticDirection
    length::Uint32
    delay::Uint16
    button::Uint16
    interval::Uint16
    start::Sint16
    _end::Sint16
    attack_length::Uint16
    attack_level::Uint16
    fade_length::Uint16
    fade_level::Uint16
end

struct SDL_HapticLeftRight
    type::SDL_HapticEffectType
    length::Uint32
    large_magnitude::Uint16
    small_magnitude::Uint16
end

struct SDL_HapticCustom
    type::SDL_HapticEffectType
    direction::SDL_HapticDirection
    length::Uint32
    delay::Uint16
    button::Uint16
    interval::Uint16
    channels::Uint8
    period::Uint16
    samples::Uint16
    data::Ptr{Uint16}
    attack_length::Uint16
    attack_level::Uint16
    fade_length::Uint16
    fade_level::Uint16
end

struct SDL_HapticEffect
    data::NTuple{72, UInt8}
end

function Base.getproperty(x::Ptr{SDL_HapticEffect}, f::Symbol)
    f === :type && return Ptr{SDL_HapticEffectType}(x + 0)
    f === :constant && return Ptr{SDL_HapticConstant}(x + 0)
    f === :periodic && return Ptr{SDL_HapticPeriodic}(x + 0)
    f === :condition && return Ptr{SDL_HapticCondition}(x + 0)
    f === :ramp && return Ptr{SDL_HapticRamp}(x + 0)
    f === :leftright && return Ptr{SDL_HapticLeftRight}(x + 0)
    f === :custom && return Ptr{SDL_HapticCustom}(x + 0)
    return getfield(x, f)
end

function Base.getproperty(x::SDL_HapticEffect, f::Symbol)
    r = Ref{SDL_HapticEffect}(x)
    ptr = Base.unsafe_convert(Ptr{SDL_HapticEffect}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{SDL_HapticEffect}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end

function Base.propertynames(x::SDL_HapticEffect, private::Bool = false)
    (:type, :constant, :periodic, :condition, :ramp, :leftright, :custom, if private
            fieldnames(typeof(x))
        else
            ()
        end...)
end

const SDL_HapticID = Uint32

function SDL_GetHaptics(count)
    @ccall libsdl3.SDL_GetHaptics(count::Ptr{Cint})::Ptr{SDL_HapticID}
end

function SDL_GetHapticNameForID(instance_id)
    @ccall libsdl3.SDL_GetHapticNameForID(instance_id::SDL_HapticID)::Ptr{Cchar}
end

function SDL_OpenHaptic(instance_id)
    @ccall libsdl3.SDL_OpenHaptic(instance_id::SDL_HapticID)::Ptr{SDL_Haptic}
end

function SDL_GetHapticFromID(instance_id)
    @ccall libsdl3.SDL_GetHapticFromID(instance_id::SDL_HapticID)::Ptr{SDL_Haptic}
end

function SDL_GetHapticID(haptic)
    @ccall libsdl3.SDL_GetHapticID(haptic::Ptr{SDL_Haptic})::SDL_HapticID
end

function SDL_GetHapticName(haptic)
    @ccall libsdl3.SDL_GetHapticName(haptic::Ptr{SDL_Haptic})::Ptr{Cchar}
end

function SDL_IsMouseHaptic()
    @ccall libsdl3.SDL_IsMouseHaptic()::Bool
end

function SDL_OpenHapticFromMouse()
    @ccall libsdl3.SDL_OpenHapticFromMouse()::Ptr{SDL_Haptic}
end

function SDL_IsJoystickHaptic(joystick)
    @ccall libsdl3.SDL_IsJoystickHaptic(joystick::Ptr{SDL_Joystick})::Bool
end

function SDL_OpenHapticFromJoystick(joystick)
    @ccall libsdl3.SDL_OpenHapticFromJoystick(joystick::Ptr{SDL_Joystick})::Ptr{SDL_Haptic}
end

function SDL_CloseHaptic(haptic)
    @ccall libsdl3.SDL_CloseHaptic(haptic::Ptr{SDL_Haptic})::Cvoid
end

function SDL_GetMaxHapticEffects(haptic)
    @ccall libsdl3.SDL_GetMaxHapticEffects(haptic::Ptr{SDL_Haptic})::Cint
end

function SDL_GetMaxHapticEffectsPlaying(haptic)
    @ccall libsdl3.SDL_GetMaxHapticEffectsPlaying(haptic::Ptr{SDL_Haptic})::Cint
end

function SDL_GetHapticFeatures(haptic)
    @ccall libsdl3.SDL_GetHapticFeatures(haptic::Ptr{SDL_Haptic})::Uint32
end

function SDL_GetNumHapticAxes(haptic)
    @ccall libsdl3.SDL_GetNumHapticAxes(haptic::Ptr{SDL_Haptic})::Cint
end

function SDL_HapticEffectSupported(haptic, effect)
    @ccall libsdl3.SDL_HapticEffectSupported(haptic::Ptr{SDL_Haptic}, effect::Ptr{SDL_HapticEffect})::Bool
end

function SDL_CreateHapticEffect(haptic, effect)
    @ccall libsdl3.SDL_CreateHapticEffect(haptic::Ptr{SDL_Haptic}, effect::Ptr{SDL_HapticEffect})::SDL_HapticEffectID
end

function SDL_UpdateHapticEffect(haptic, effect, data)
    @ccall libsdl3.SDL_UpdateHapticEffect(haptic::Ptr{SDL_Haptic}, effect::SDL_HapticEffectID, data::Ptr{SDL_HapticEffect})::Bool
end

function SDL_RunHapticEffect(haptic, effect, iterations)
    @ccall libsdl3.SDL_RunHapticEffect(haptic::Ptr{SDL_Haptic}, effect::SDL_HapticEffectID, iterations::Uint32)::Bool
end

function SDL_StopHapticEffect(haptic, effect)
    @ccall libsdl3.SDL_StopHapticEffect(haptic::Ptr{SDL_Haptic}, effect::SDL_HapticEffectID)::Bool
end

function SDL_DestroyHapticEffect(haptic, effect)
    @ccall libsdl3.SDL_DestroyHapticEffect(haptic::Ptr{SDL_Haptic}, effect::SDL_HapticEffectID)::Cvoid
end

function SDL_GetHapticEffectStatus(haptic, effect)
    @ccall libsdl3.SDL_GetHapticEffectStatus(haptic::Ptr{SDL_Haptic}, effect::SDL_HapticEffectID)::Bool
end

function SDL_SetHapticGain(haptic, gain)
    @ccall libsdl3.SDL_SetHapticGain(haptic::Ptr{SDL_Haptic}, gain::Cint)::Bool
end

function SDL_SetHapticAutocenter(haptic, autocenter)
    @ccall libsdl3.SDL_SetHapticAutocenter(haptic::Ptr{SDL_Haptic}, autocenter::Cint)::Bool
end

function SDL_PauseHaptic(haptic)
    @ccall libsdl3.SDL_PauseHaptic(haptic::Ptr{SDL_Haptic})::Bool
end

function SDL_ResumeHaptic(haptic)
    @ccall libsdl3.SDL_ResumeHaptic(haptic::Ptr{SDL_Haptic})::Bool
end

function SDL_StopHapticEffects(haptic)
    @ccall libsdl3.SDL_StopHapticEffects(haptic::Ptr{SDL_Haptic})::Bool
end

function SDL_HapticRumbleSupported(haptic)
    @ccall libsdl3.SDL_HapticRumbleSupported(haptic::Ptr{SDL_Haptic})::Bool
end

function SDL_InitHapticRumble(haptic)
    @ccall libsdl3.SDL_InitHapticRumble(haptic::Ptr{SDL_Haptic})::Bool
end

function SDL_PlayHapticRumble(haptic, strength, length)
    @ccall libsdl3.SDL_PlayHapticRumble(haptic::Ptr{SDL_Haptic}, strength::Cfloat, length::Uint32)::Bool
end

function SDL_StopHapticRumble(haptic)
    @ccall libsdl3.SDL_StopHapticRumble(haptic::Ptr{SDL_Haptic})::Bool
end

mutable struct SDL_hid_device end

const SDL_hid_bus_type = UInt32
const SDL_HID_API_BUS_UNKNOWN = 0 % UInt32
const SDL_HID_API_BUS_USB = 1 % UInt32
const SDL_HID_API_BUS_BLUETOOTH = 2 % UInt32
const SDL_HID_API_BUS_I2C = 3 % UInt32
const SDL_HID_API_BUS_SPI = 4 % UInt32

struct SDL_hid_device_info
    path::Ptr{Cchar}
    vendor_id::Cushort
    product_id::Cushort
    serial_number::Ptr{Cwchar_t}
    release_number::Cushort
    manufacturer_string::Ptr{Cwchar_t}
    product_string::Ptr{Cwchar_t}
    usage_page::Cushort
    usage::Cushort
    interface_number::Cint
    interface_class::Cint
    interface_subclass::Cint
    interface_protocol::Cint
    bus_type::SDL_hid_bus_type
    next::Ptr{SDL_hid_device_info}
end

function SDL_hid_init()
    @ccall libsdl3.SDL_hid_init()::Cint
end

function SDL_hid_exit()
    @ccall libsdl3.SDL_hid_exit()::Cint
end

function SDL_hid_device_change_count()
    @ccall libsdl3.SDL_hid_device_change_count()::Uint32
end

function SDL_hid_enumerate(vendor_id, product_id)
    @ccall libsdl3.SDL_hid_enumerate(vendor_id::Cushort, product_id::Cushort)::Ptr{SDL_hid_device_info}
end

function SDL_hid_free_enumeration(devs)
    @ccall libsdl3.SDL_hid_free_enumeration(devs::Ptr{SDL_hid_device_info})::Cvoid
end

function SDL_hid_open(vendor_id, product_id, serial_number)
    @ccall libsdl3.SDL_hid_open(vendor_id::Cushort, product_id::Cushort, serial_number::Ptr{Cwchar_t})::Ptr{SDL_hid_device}
end

function SDL_hid_open_path(path)
    @ccall libsdl3.SDL_hid_open_path(path::Ptr{Cchar})::Ptr{SDL_hid_device}
end

function SDL_hid_get_properties(dev)
    @ccall libsdl3.SDL_hid_get_properties(dev::Ptr{SDL_hid_device})::SDL_PropertiesID
end

function SDL_hid_write(dev, data, length)
    @ccall libsdl3.SDL_hid_write(dev::Ptr{SDL_hid_device}, data::Ptr{Cuchar}, length::Csize_t)::Cint
end

function SDL_hid_read_timeout(dev, data, length, milliseconds)
    @ccall libsdl3.SDL_hid_read_timeout(dev::Ptr{SDL_hid_device}, data::Ptr{Cuchar}, length::Csize_t, milliseconds::Cint)::Cint
end

function SDL_hid_read(dev, data, length)
    @ccall libsdl3.SDL_hid_read(dev::Ptr{SDL_hid_device}, data::Ptr{Cuchar}, length::Csize_t)::Cint
end

function SDL_hid_set_nonblocking(dev, nonblock)
    @ccall libsdl3.SDL_hid_set_nonblocking(dev::Ptr{SDL_hid_device}, nonblock::Cint)::Cint
end

function SDL_hid_send_feature_report(dev, data, length)
    @ccall libsdl3.SDL_hid_send_feature_report(dev::Ptr{SDL_hid_device}, data::Ptr{Cuchar}, length::Csize_t)::Cint
end

function SDL_hid_get_feature_report(dev, data, length)
    @ccall libsdl3.SDL_hid_get_feature_report(dev::Ptr{SDL_hid_device}, data::Ptr{Cuchar}, length::Csize_t)::Cint
end

function SDL_hid_get_input_report(dev, data, length)
    @ccall libsdl3.SDL_hid_get_input_report(dev::Ptr{SDL_hid_device}, data::Ptr{Cuchar}, length::Csize_t)::Cint
end

function SDL_hid_close(dev)
    @ccall libsdl3.SDL_hid_close(dev::Ptr{SDL_hid_device})::Cint
end

function SDL_hid_get_manufacturer_string(dev, string, maxlen)
    @ccall libsdl3.SDL_hid_get_manufacturer_string(dev::Ptr{SDL_hid_device}, string::Ptr{Cwchar_t}, maxlen::Csize_t)::Cint
end

function SDL_hid_get_product_string(dev, string, maxlen)
    @ccall libsdl3.SDL_hid_get_product_string(dev::Ptr{SDL_hid_device}, string::Ptr{Cwchar_t}, maxlen::Csize_t)::Cint
end

function SDL_hid_get_serial_number_string(dev, string, maxlen)
    @ccall libsdl3.SDL_hid_get_serial_number_string(dev::Ptr{SDL_hid_device}, string::Ptr{Cwchar_t}, maxlen::Csize_t)::Cint
end

function SDL_hid_get_indexed_string(dev, string_index, string, maxlen)
    @ccall libsdl3.SDL_hid_get_indexed_string(dev::Ptr{SDL_hid_device}, string_index::Cint, string::Ptr{Cwchar_t}, maxlen::Csize_t)::Cint
end

function SDL_hid_get_device_info(dev)
    @ccall libsdl3.SDL_hid_get_device_info(dev::Ptr{SDL_hid_device})::Ptr{SDL_hid_device_info}
end

function SDL_hid_get_report_descriptor(dev, buf, buf_size)
    @ccall libsdl3.SDL_hid_get_report_descriptor(dev::Ptr{SDL_hid_device}, buf::Ptr{Cuchar}, buf_size::Csize_t)::Cint
end

function SDL_hid_ble_scan(active)
    @ccall libsdl3.SDL_hid_ble_scan(active::Bool)::Cvoid
end

const SDL_HintPriority = UInt32
const SDL_HINT_DEFAULT = 0 % UInt32
const SDL_HINT_NORMAL = 1 % UInt32
const SDL_HINT_OVERRIDE = 2 % UInt32

function SDL_SetHintWithPriority(name, value, priority)
    @ccall libsdl3.SDL_SetHintWithPriority(name::Ptr{Cchar}, value::Ptr{Cchar}, priority::SDL_HintPriority)::Bool
end

function SDL_SetHint(name, value)
    @ccall libsdl3.SDL_SetHint(name::Ptr{Cchar}, value::Ptr{Cchar})::Bool
end

function SDL_ResetHint(name)
    @ccall libsdl3.SDL_ResetHint(name::Ptr{Cchar})::Bool
end

function SDL_ResetHints()
    @ccall libsdl3.SDL_ResetHints()::Cvoid
end

function SDL_GetHint(name)
    @ccall libsdl3.SDL_GetHint(name::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_GetHintBoolean(name, default_value)
    @ccall libsdl3.SDL_GetHintBoolean(name::Ptr{Cchar}, default_value::Bool)::Bool
end

# typedef void ( SDLCALL * SDL_HintCallback ) ( void * userdata , const char * name , const char * oldValue , const char * newValue )
const SDL_HintCallback = Ptr{Cvoid}

function SDL_AddHintCallback(name, callback, userdata)
    @ccall libsdl3.SDL_AddHintCallback(name::Ptr{Cchar}, callback::SDL_HintCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_RemoveHintCallback(name, callback, userdata)
    @ccall libsdl3.SDL_RemoveHintCallback(name::Ptr{Cchar}, callback::SDL_HintCallback, userdata::Ptr{Cvoid})::Cvoid
end

const SDL_InitFlags = Uint32

const SDL_AppResult = UInt32
const SDL_APP_CONTINUE = 0 % UInt32
const SDL_APP_SUCCESS = 1 % UInt32
const SDL_APP_FAILURE = 2 % UInt32

# typedef SDL_AppResult ( SDLCALL * SDL_AppInit_func ) ( void * * appstate , int argc , char * argv [ ] )
const SDL_AppInit_func = Ptr{Cvoid}

# typedef SDL_AppResult ( SDLCALL * SDL_AppIterate_func ) ( void * appstate )
const SDL_AppIterate_func = Ptr{Cvoid}

# typedef SDL_AppResult ( SDLCALL * SDL_AppEvent_func ) ( void * appstate , SDL_Event * event )
const SDL_AppEvent_func = Ptr{Cvoid}

# typedef void ( SDLCALL * SDL_AppQuit_func ) ( void * appstate , SDL_AppResult result )
const SDL_AppQuit_func = Ptr{Cvoid}

function SDL_Init(flags)
    @ccall libsdl3.SDL_Init(flags::SDL_InitFlags)::Bool
end

function SDL_InitSubSystem(flags)
    @ccall libsdl3.SDL_InitSubSystem(flags::SDL_InitFlags)::Bool
end

function SDL_QuitSubSystem(flags)
    @ccall libsdl3.SDL_QuitSubSystem(flags::SDL_InitFlags)::Cvoid
end

function SDL_WasInit(flags)
    @ccall libsdl3.SDL_WasInit(flags::SDL_InitFlags)::SDL_InitFlags
end

function SDL_Quit()
    @ccall libsdl3.SDL_Quit()::Cvoid
end

function SDL_IsMainThread()
    @ccall libsdl3.SDL_IsMainThread()::Bool
end

# typedef void ( SDLCALL * SDL_MainThreadCallback ) ( void * userdata )
const SDL_MainThreadCallback = Ptr{Cvoid}

function SDL_RunOnMainThread(callback, userdata, wait_complete)
    @ccall libsdl3.SDL_RunOnMainThread(callback::SDL_MainThreadCallback, userdata::Ptr{Cvoid}, wait_complete::Bool)::Bool
end

function SDL_SetAppMetadata(appname, appversion, appidentifier)
    @ccall libsdl3.SDL_SetAppMetadata(appname::Ptr{Cchar}, appversion::Ptr{Cchar}, appidentifier::Ptr{Cchar})::Bool
end

function SDL_SetAppMetadataProperty(name, value)
    @ccall libsdl3.SDL_SetAppMetadataProperty(name::Ptr{Cchar}, value::Ptr{Cchar})::Bool
end

function SDL_GetAppMetadataProperty(name)
    @ccall libsdl3.SDL_GetAppMetadataProperty(name::Ptr{Cchar})::Ptr{Cchar}
end

const SDL_IOStatus = UInt32
const SDL_IO_STATUS_READY = 0 % UInt32
const SDL_IO_STATUS_ERROR = 1 % UInt32
const SDL_IO_STATUS_EOF = 2 % UInt32
const SDL_IO_STATUS_NOT_READY = 3 % UInt32
const SDL_IO_STATUS_READONLY = 4 % UInt32
const SDL_IO_STATUS_WRITEONLY = 5 % UInt32

const SDL_IOWhence = UInt32
const SDL_IO_SEEK_SET = 0 % UInt32
const SDL_IO_SEEK_CUR = 1 % UInt32
const SDL_IO_SEEK_END = 2 % UInt32

struct SDL_IOStreamInterface
    version::Uint32
    size::Ptr{Cvoid}
    seek::Ptr{Cvoid}
    read::Ptr{Cvoid}
    write::Ptr{Cvoid}
    flush::Ptr{Cvoid}
    close::Ptr{Cvoid}
end

function SDL_IOFromFile(file, mode)
    @ccall libsdl3.SDL_IOFromFile(file::Ptr{Cchar}, mode::Ptr{Cchar})::Ptr{SDL_IOStream}
end

function SDL_IOFromMem(mem, size)
    @ccall libsdl3.SDL_IOFromMem(mem::Ptr{Cvoid}, size::Csize_t)::Ptr{SDL_IOStream}
end

function SDL_IOFromConstMem(mem, size)
    @ccall libsdl3.SDL_IOFromConstMem(mem::Ptr{Cvoid}, size::Csize_t)::Ptr{SDL_IOStream}
end

function SDL_IOFromDynamicMem()
    @ccall libsdl3.SDL_IOFromDynamicMem()::Ptr{SDL_IOStream}
end

function SDL_OpenIO(iface, userdata)
    @ccall libsdl3.SDL_OpenIO(iface::Ptr{SDL_IOStreamInterface}, userdata::Ptr{Cvoid})::Ptr{SDL_IOStream}
end

function SDL_CloseIO(context)
    @ccall libsdl3.SDL_CloseIO(context::Ptr{SDL_IOStream})::Bool
end

function SDL_GetIOProperties(context)
    @ccall libsdl3.SDL_GetIOProperties(context::Ptr{SDL_IOStream})::SDL_PropertiesID
end

function SDL_GetIOStatus(context)
    @ccall libsdl3.SDL_GetIOStatus(context::Ptr{SDL_IOStream})::SDL_IOStatus
end

function SDL_GetIOSize(context)
    @ccall libsdl3.SDL_GetIOSize(context::Ptr{SDL_IOStream})::Sint64
end

function SDL_SeekIO(context, offset, whence)
    @ccall libsdl3.SDL_SeekIO(context::Ptr{SDL_IOStream}, offset::Sint64, whence::SDL_IOWhence)::Sint64
end

function SDL_TellIO(context)
    @ccall libsdl3.SDL_TellIO(context::Ptr{SDL_IOStream})::Sint64
end

function SDL_ReadIO(context, ptr, size)
    @ccall libsdl3.SDL_ReadIO(context::Ptr{SDL_IOStream}, ptr::Ptr{Cvoid}, size::Csize_t)::Csize_t
end

function SDL_WriteIO(context, ptr, size)
    @ccall libsdl3.SDL_WriteIO(context::Ptr{SDL_IOStream}, ptr::Ptr{Cvoid}, size::Csize_t)::Csize_t
end

function SDL_FlushIO(context)
    @ccall libsdl3.SDL_FlushIO(context::Ptr{SDL_IOStream})::Bool
end

function SDL_LoadFile_IO(src, datasize, closeio)
    @ccall libsdl3.SDL_LoadFile_IO(src::Ptr{SDL_IOStream}, datasize::Ptr{Csize_t}, closeio::Bool)::Ptr{Cvoid}
end

function SDL_LoadFile(file, datasize)
    @ccall libsdl3.SDL_LoadFile(file::Ptr{Cchar}, datasize::Ptr{Csize_t})::Ptr{Cvoid}
end

function SDL_SaveFile_IO(src, data, datasize, closeio)
    @ccall libsdl3.SDL_SaveFile_IO(src::Ptr{SDL_IOStream}, data::Ptr{Cvoid}, datasize::Csize_t, closeio::Bool)::Bool
end

function SDL_SaveFile(file, data, datasize)
    @ccall libsdl3.SDL_SaveFile(file::Ptr{Cchar}, data::Ptr{Cvoid}, datasize::Csize_t)::Bool
end

function SDL_ReadU8(src, value)
    @ccall libsdl3.SDL_ReadU8(src::Ptr{SDL_IOStream}, value::Ptr{Uint8})::Bool
end

const Sint8 = Int8

function SDL_ReadS8(src, value)
    @ccall libsdl3.SDL_ReadS8(src::Ptr{SDL_IOStream}, value::Ptr{Sint8})::Bool
end

function SDL_ReadU16LE(src, value)
    @ccall libsdl3.SDL_ReadU16LE(src::Ptr{SDL_IOStream}, value::Ptr{Uint16})::Bool
end

function SDL_ReadS16LE(src, value)
    @ccall libsdl3.SDL_ReadS16LE(src::Ptr{SDL_IOStream}, value::Ptr{Sint16})::Bool
end

function SDL_ReadU16BE(src, value)
    @ccall libsdl3.SDL_ReadU16BE(src::Ptr{SDL_IOStream}, value::Ptr{Uint16})::Bool
end

function SDL_ReadS16BE(src, value)
    @ccall libsdl3.SDL_ReadS16BE(src::Ptr{SDL_IOStream}, value::Ptr{Sint16})::Bool
end

function SDL_ReadU32LE(src, value)
    @ccall libsdl3.SDL_ReadU32LE(src::Ptr{SDL_IOStream}, value::Ptr{Uint32})::Bool
end

function SDL_ReadS32LE(src, value)
    @ccall libsdl3.SDL_ReadS32LE(src::Ptr{SDL_IOStream}, value::Ptr{Sint32})::Bool
end

function SDL_ReadU32BE(src, value)
    @ccall libsdl3.SDL_ReadU32BE(src::Ptr{SDL_IOStream}, value::Ptr{Uint32})::Bool
end

function SDL_ReadS32BE(src, value)
    @ccall libsdl3.SDL_ReadS32BE(src::Ptr{SDL_IOStream}, value::Ptr{Sint32})::Bool
end

function SDL_ReadU64LE(src, value)
    @ccall libsdl3.SDL_ReadU64LE(src::Ptr{SDL_IOStream}, value::Ptr{Uint64})::Bool
end

function SDL_ReadS64LE(src, value)
    @ccall libsdl3.SDL_ReadS64LE(src::Ptr{SDL_IOStream}, value::Ptr{Sint64})::Bool
end

function SDL_ReadU64BE(src, value)
    @ccall libsdl3.SDL_ReadU64BE(src::Ptr{SDL_IOStream}, value::Ptr{Uint64})::Bool
end

function SDL_ReadS64BE(src, value)
    @ccall libsdl3.SDL_ReadS64BE(src::Ptr{SDL_IOStream}, value::Ptr{Sint64})::Bool
end

function SDL_WriteU8(dst, value)
    @ccall libsdl3.SDL_WriteU8(dst::Ptr{SDL_IOStream}, value::Uint8)::Bool
end

function SDL_WriteS8(dst, value)
    @ccall libsdl3.SDL_WriteS8(dst::Ptr{SDL_IOStream}, value::Sint8)::Bool
end

function SDL_WriteU16LE(dst, value)
    @ccall libsdl3.SDL_WriteU16LE(dst::Ptr{SDL_IOStream}, value::Uint16)::Bool
end

function SDL_WriteS16LE(dst, value)
    @ccall libsdl3.SDL_WriteS16LE(dst::Ptr{SDL_IOStream}, value::Sint16)::Bool
end

function SDL_WriteU16BE(dst, value)
    @ccall libsdl3.SDL_WriteU16BE(dst::Ptr{SDL_IOStream}, value::Uint16)::Bool
end

function SDL_WriteS16BE(dst, value)
    @ccall libsdl3.SDL_WriteS16BE(dst::Ptr{SDL_IOStream}, value::Sint16)::Bool
end

function SDL_WriteU32LE(dst, value)
    @ccall libsdl3.SDL_WriteU32LE(dst::Ptr{SDL_IOStream}, value::Uint32)::Bool
end

function SDL_WriteS32LE(dst, value)
    @ccall libsdl3.SDL_WriteS32LE(dst::Ptr{SDL_IOStream}, value::Sint32)::Bool
end

function SDL_WriteU32BE(dst, value)
    @ccall libsdl3.SDL_WriteU32BE(dst::Ptr{SDL_IOStream}, value::Uint32)::Bool
end

function SDL_WriteS32BE(dst, value)
    @ccall libsdl3.SDL_WriteS32BE(dst::Ptr{SDL_IOStream}, value::Sint32)::Bool
end

function SDL_WriteU64LE(dst, value)
    @ccall libsdl3.SDL_WriteU64LE(dst::Ptr{SDL_IOStream}, value::Uint64)::Bool
end

function SDL_WriteS64LE(dst, value)
    @ccall libsdl3.SDL_WriteS64LE(dst::Ptr{SDL_IOStream}, value::Sint64)::Bool
end

function SDL_WriteU64BE(dst, value)
    @ccall libsdl3.SDL_WriteU64BE(dst::Ptr{SDL_IOStream}, value::Uint64)::Bool
end

function SDL_WriteS64BE(dst, value)
    @ccall libsdl3.SDL_WriteS64BE(dst::Ptr{SDL_IOStream}, value::Sint64)::Bool
end

const SDL_JoystickType = UInt32
const SDL_JOYSTICK_TYPE_UNKNOWN = 0 % UInt32
const SDL_JOYSTICK_TYPE_GAMEPAD = 1 % UInt32
const SDL_JOYSTICK_TYPE_WHEEL = 2 % UInt32
const SDL_JOYSTICK_TYPE_ARCADE_STICK = 3 % UInt32
const SDL_JOYSTICK_TYPE_FLIGHT_STICK = 4 % UInt32
const SDL_JOYSTICK_TYPE_DANCE_PAD = 5 % UInt32
const SDL_JOYSTICK_TYPE_GUITAR = 6 % UInt32
const SDL_JOYSTICK_TYPE_DRUM_KIT = 7 % UInt32
const SDL_JOYSTICK_TYPE_ARCADE_PAD = 8 % UInt32
const SDL_JOYSTICK_TYPE_THROTTLE = 9 % UInt32
const SDL_JOYSTICK_TYPE_COUNT = 10 % UInt32

function SDL_LockJoysticks()
    @ccall libsdl3.SDL_LockJoysticks()::Cvoid
end

function SDL_UnlockJoysticks()
    @ccall libsdl3.SDL_UnlockJoysticks()::Cvoid
end

function SDL_HasJoystick()
    @ccall libsdl3.SDL_HasJoystick()::Bool
end

function SDL_GetJoysticks(count)
    @ccall libsdl3.SDL_GetJoysticks(count::Ptr{Cint})::Ptr{SDL_JoystickID}
end

function SDL_GetJoystickNameForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickNameForID(instance_id::SDL_JoystickID)::Ptr{Cchar}
end

function SDL_GetJoystickPathForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickPathForID(instance_id::SDL_JoystickID)::Ptr{Cchar}
end

function SDL_GetJoystickPlayerIndexForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickPlayerIndexForID(instance_id::SDL_JoystickID)::Cint
end

function SDL_GetJoystickGUIDForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickGUIDForID(instance_id::SDL_JoystickID)::SDL_GUID
end

function SDL_GetJoystickVendorForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickVendorForID(instance_id::SDL_JoystickID)::Uint16
end

function SDL_GetJoystickProductForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickProductForID(instance_id::SDL_JoystickID)::Uint16
end

function SDL_GetJoystickProductVersionForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickProductVersionForID(instance_id::SDL_JoystickID)::Uint16
end

function SDL_GetJoystickTypeForID(instance_id)
    @ccall libsdl3.SDL_GetJoystickTypeForID(instance_id::SDL_JoystickID)::SDL_JoystickType
end

function SDL_OpenJoystick(instance_id)
    @ccall libsdl3.SDL_OpenJoystick(instance_id::SDL_JoystickID)::Ptr{SDL_Joystick}
end

function SDL_GetJoystickFromID(instance_id)
    @ccall libsdl3.SDL_GetJoystickFromID(instance_id::SDL_JoystickID)::Ptr{SDL_Joystick}
end

function SDL_GetJoystickFromPlayerIndex(player_index)
    @ccall libsdl3.SDL_GetJoystickFromPlayerIndex(player_index::Cint)::Ptr{SDL_Joystick}
end

struct SDL_VirtualJoystickTouchpadDesc
    nfingers::Uint16
    padding::NTuple{3, Uint16}
end

struct SDL_VirtualJoystickSensorDesc
    type::SDL_SensorType
    rate::Cfloat
end

struct SDL_VirtualJoystickDesc
    version::Uint32
    type::Uint16
    padding::Uint16
    vendor_id::Uint16
    product_id::Uint16
    naxes::Uint16
    nbuttons::Uint16
    nballs::Uint16
    nhats::Uint16
    ntouchpads::Uint16
    nsensors::Uint16
    padding2::NTuple{2, Uint16}
    button_mask::Uint32
    axis_mask::Uint32
    name::Ptr{Cchar}
    touchpads::Ptr{SDL_VirtualJoystickTouchpadDesc}
    sensors::Ptr{SDL_VirtualJoystickSensorDesc}
    userdata::Ptr{Cvoid}
    Update::Ptr{Cvoid}
    SetPlayerIndex::Ptr{Cvoid}
    Rumble::Ptr{Cvoid}
    RumbleTriggers::Ptr{Cvoid}
    SetLED::Ptr{Cvoid}
    SendEffect::Ptr{Cvoid}
    SetSensorsEnabled::Ptr{Cvoid}
    Cleanup::Ptr{Cvoid}
end

function SDL_AttachVirtualJoystick(desc)
    @ccall libsdl3.SDL_AttachVirtualJoystick(desc::Ptr{SDL_VirtualJoystickDesc})::SDL_JoystickID
end

function SDL_DetachVirtualJoystick(instance_id)
    @ccall libsdl3.SDL_DetachVirtualJoystick(instance_id::SDL_JoystickID)::Bool
end

function SDL_IsJoystickVirtual(instance_id)
    @ccall libsdl3.SDL_IsJoystickVirtual(instance_id::SDL_JoystickID)::Bool
end

function SDL_SetJoystickVirtualAxis(joystick, axis, value)
    @ccall libsdl3.SDL_SetJoystickVirtualAxis(joystick::Ptr{SDL_Joystick}, axis::Cint, value::Sint16)::Bool
end

function SDL_SetJoystickVirtualBall(joystick, ball, xrel, yrel)
    @ccall libsdl3.SDL_SetJoystickVirtualBall(joystick::Ptr{SDL_Joystick}, ball::Cint, xrel::Sint16, yrel::Sint16)::Bool
end

function SDL_SetJoystickVirtualButton(joystick, button, down)
    @ccall libsdl3.SDL_SetJoystickVirtualButton(joystick::Ptr{SDL_Joystick}, button::Cint, down::Bool)::Bool
end

function SDL_SetJoystickVirtualHat(joystick, hat, value)
    @ccall libsdl3.SDL_SetJoystickVirtualHat(joystick::Ptr{SDL_Joystick}, hat::Cint, value::Uint8)::Bool
end

function SDL_SetJoystickVirtualTouchpad(joystick, touchpad, finger, down, x, y, pressure)
    @ccall libsdl3.SDL_SetJoystickVirtualTouchpad(joystick::Ptr{SDL_Joystick}, touchpad::Cint, finger::Cint, down::Bool, x::Cfloat, y::Cfloat, pressure::Cfloat)::Bool
end

function SDL_SendJoystickVirtualSensorData(joystick, type, sensor_timestamp, data, num_values)
    @ccall libsdl3.SDL_SendJoystickVirtualSensorData(joystick::Ptr{SDL_Joystick}, type::SDL_SensorType, sensor_timestamp::Uint64, data::Ptr{Cfloat}, num_values::Cint)::Bool
end

function SDL_GetJoystickProperties(joystick)
    @ccall libsdl3.SDL_GetJoystickProperties(joystick::Ptr{SDL_Joystick})::SDL_PropertiesID
end

function SDL_GetJoystickName(joystick)
    @ccall libsdl3.SDL_GetJoystickName(joystick::Ptr{SDL_Joystick})::Ptr{Cchar}
end

function SDL_GetJoystickPath(joystick)
    @ccall libsdl3.SDL_GetJoystickPath(joystick::Ptr{SDL_Joystick})::Ptr{Cchar}
end

function SDL_GetJoystickPlayerIndex(joystick)
    @ccall libsdl3.SDL_GetJoystickPlayerIndex(joystick::Ptr{SDL_Joystick})::Cint
end

function SDL_SetJoystickPlayerIndex(joystick, player_index)
    @ccall libsdl3.SDL_SetJoystickPlayerIndex(joystick::Ptr{SDL_Joystick}, player_index::Cint)::Bool
end

function SDL_GetJoystickGUID(joystick)
    @ccall libsdl3.SDL_GetJoystickGUID(joystick::Ptr{SDL_Joystick})::SDL_GUID
end

function SDL_GetJoystickVendor(joystick)
    @ccall libsdl3.SDL_GetJoystickVendor(joystick::Ptr{SDL_Joystick})::Uint16
end

function SDL_GetJoystickProduct(joystick)
    @ccall libsdl3.SDL_GetJoystickProduct(joystick::Ptr{SDL_Joystick})::Uint16
end

function SDL_GetJoystickProductVersion(joystick)
    @ccall libsdl3.SDL_GetJoystickProductVersion(joystick::Ptr{SDL_Joystick})::Uint16
end

function SDL_GetJoystickFirmwareVersion(joystick)
    @ccall libsdl3.SDL_GetJoystickFirmwareVersion(joystick::Ptr{SDL_Joystick})::Uint16
end

function SDL_GetJoystickSerial(joystick)
    @ccall libsdl3.SDL_GetJoystickSerial(joystick::Ptr{SDL_Joystick})::Ptr{Cchar}
end

function SDL_GetJoystickType(joystick)
    @ccall libsdl3.SDL_GetJoystickType(joystick::Ptr{SDL_Joystick})::SDL_JoystickType
end

function SDL_GetJoystickGUIDInfo(guid, vendor, product, version, crc16)
    @ccall libsdl3.SDL_GetJoystickGUIDInfo(guid::SDL_GUID, vendor::Ptr{Uint16}, product::Ptr{Uint16}, version::Ptr{Uint16}, crc16::Ptr{Uint16})::Cvoid
end

function SDL_JoystickConnected(joystick)
    @ccall libsdl3.SDL_JoystickConnected(joystick::Ptr{SDL_Joystick})::Bool
end

function SDL_GetJoystickID(joystick)
    @ccall libsdl3.SDL_GetJoystickID(joystick::Ptr{SDL_Joystick})::SDL_JoystickID
end

function SDL_GetNumJoystickAxes(joystick)
    @ccall libsdl3.SDL_GetNumJoystickAxes(joystick::Ptr{SDL_Joystick})::Cint
end

function SDL_GetNumJoystickBalls(joystick)
    @ccall libsdl3.SDL_GetNumJoystickBalls(joystick::Ptr{SDL_Joystick})::Cint
end

function SDL_GetNumJoystickHats(joystick)
    @ccall libsdl3.SDL_GetNumJoystickHats(joystick::Ptr{SDL_Joystick})::Cint
end

function SDL_GetNumJoystickButtons(joystick)
    @ccall libsdl3.SDL_GetNumJoystickButtons(joystick::Ptr{SDL_Joystick})::Cint
end

function SDL_SetJoystickEventsEnabled(enabled)
    @ccall libsdl3.SDL_SetJoystickEventsEnabled(enabled::Bool)::Cvoid
end

function SDL_JoystickEventsEnabled()
    @ccall libsdl3.SDL_JoystickEventsEnabled()::Bool
end

function SDL_UpdateJoysticks()
    @ccall libsdl3.SDL_UpdateJoysticks()::Cvoid
end

function SDL_GetJoystickAxis(joystick, axis)
    @ccall libsdl3.SDL_GetJoystickAxis(joystick::Ptr{SDL_Joystick}, axis::Cint)::Sint16
end

function SDL_GetJoystickAxisInitialState(joystick, axis, state)
    @ccall libsdl3.SDL_GetJoystickAxisInitialState(joystick::Ptr{SDL_Joystick}, axis::Cint, state::Ptr{Sint16})::Bool
end

function SDL_GetJoystickBall(joystick, ball, dx, dy)
    @ccall libsdl3.SDL_GetJoystickBall(joystick::Ptr{SDL_Joystick}, ball::Cint, dx::Ptr{Cint}, dy::Ptr{Cint})::Bool
end

function SDL_GetJoystickHat(joystick, hat)
    @ccall libsdl3.SDL_GetJoystickHat(joystick::Ptr{SDL_Joystick}, hat::Cint)::Uint8
end

function SDL_GetJoystickButton(joystick, button)
    @ccall libsdl3.SDL_GetJoystickButton(joystick::Ptr{SDL_Joystick}, button::Cint)::Bool
end

function SDL_RumbleJoystick(joystick, low_frequency_rumble, high_frequency_rumble, duration_ms)
    @ccall libsdl3.SDL_RumbleJoystick(joystick::Ptr{SDL_Joystick}, low_frequency_rumble::Uint16, high_frequency_rumble::Uint16, duration_ms::Uint32)::Bool
end

function SDL_RumbleJoystickTriggers(joystick, left_rumble, right_rumble, duration_ms)
    @ccall libsdl3.SDL_RumbleJoystickTriggers(joystick::Ptr{SDL_Joystick}, left_rumble::Uint16, right_rumble::Uint16, duration_ms::Uint32)::Bool
end

function SDL_SetJoystickLED(joystick, red, green, blue)
    @ccall libsdl3.SDL_SetJoystickLED(joystick::Ptr{SDL_Joystick}, red::Uint8, green::Uint8, blue::Uint8)::Bool
end

function SDL_SendJoystickEffect(joystick, data, size)
    @ccall libsdl3.SDL_SendJoystickEffect(joystick::Ptr{SDL_Joystick}, data::Ptr{Cvoid}, size::Cint)::Bool
end

function SDL_CloseJoystick(joystick)
    @ccall libsdl3.SDL_CloseJoystick(joystick::Ptr{SDL_Joystick})::Cvoid
end

function SDL_GetJoystickConnectionState(joystick)
    @ccall libsdl3.SDL_GetJoystickConnectionState(joystick::Ptr{SDL_Joystick})::SDL_JoystickConnectionState
end

function SDL_GetJoystickPowerInfo(joystick, percent)
    @ccall libsdl3.SDL_GetJoystickPowerInfo(joystick::Ptr{SDL_Joystick}, percent::Ptr{Cint})::SDL_PowerState
end

function SDL_HasKeyboard()
    @ccall libsdl3.SDL_HasKeyboard()::Bool
end

function SDL_GetKeyboards(count)
    @ccall libsdl3.SDL_GetKeyboards(count::Ptr{Cint})::Ptr{SDL_KeyboardID}
end

function SDL_GetKeyboardNameForID(instance_id)
    @ccall libsdl3.SDL_GetKeyboardNameForID(instance_id::SDL_KeyboardID)::Ptr{Cchar}
end

function SDL_GetKeyboardFocus()
    @ccall libsdl3.SDL_GetKeyboardFocus()::Ptr{SDL_Window}
end

function SDL_GetKeyboardState(numkeys)
    @ccall libsdl3.SDL_GetKeyboardState(numkeys::Ptr{Cint})::Ptr{Bool}
end

function SDL_ResetKeyboard()
    @ccall libsdl3.SDL_ResetKeyboard()::Cvoid
end

function SDL_GetModState()
    @ccall libsdl3.SDL_GetModState()::SDL_Keymod
end

function SDL_SetModState(modstate)
    @ccall libsdl3.SDL_SetModState(modstate::SDL_Keymod)::Cvoid
end

function SDL_GetKeyFromScancode(scancode, modstate, key_event)
    @ccall libsdl3.SDL_GetKeyFromScancode(scancode::SDL_Scancode, modstate::SDL_Keymod, key_event::Bool)::SDL_Keycode
end

function SDL_GetScancodeFromKey(key, modstate)
    @ccall libsdl3.SDL_GetScancodeFromKey(key::SDL_Keycode, modstate::Ptr{SDL_Keymod})::SDL_Scancode
end

function SDL_SetScancodeName(scancode, name)
    @ccall libsdl3.SDL_SetScancodeName(scancode::SDL_Scancode, name::Ptr{Cchar})::Bool
end

function SDL_GetScancodeName(scancode)
    @ccall libsdl3.SDL_GetScancodeName(scancode::SDL_Scancode)::Ptr{Cchar}
end

function SDL_GetScancodeFromName(name)
    @ccall libsdl3.SDL_GetScancodeFromName(name::Ptr{Cchar})::SDL_Scancode
end

function SDL_GetKeyName(key)
    @ccall libsdl3.SDL_GetKeyName(key::SDL_Keycode)::Ptr{Cchar}
end

function SDL_GetKeyFromName(name)
    @ccall libsdl3.SDL_GetKeyFromName(name::Ptr{Cchar})::SDL_Keycode
end

function SDL_StartTextInput(window)
    @ccall libsdl3.SDL_StartTextInput(window::Ptr{SDL_Window})::Bool
end

const SDL_TextInputType = UInt32
const SDL_TEXTINPUT_TYPE_TEXT = 0 % UInt32
const SDL_TEXTINPUT_TYPE_TEXT_NAME = 1 % UInt32
const SDL_TEXTINPUT_TYPE_TEXT_EMAIL = 2 % UInt32
const SDL_TEXTINPUT_TYPE_TEXT_USERNAME = 3 % UInt32
const SDL_TEXTINPUT_TYPE_TEXT_PASSWORD_HIDDEN = 4 % UInt32
const SDL_TEXTINPUT_TYPE_TEXT_PASSWORD_VISIBLE = 5 % UInt32
const SDL_TEXTINPUT_TYPE_NUMBER = 6 % UInt32
const SDL_TEXTINPUT_TYPE_NUMBER_PASSWORD_HIDDEN = 7 % UInt32
const SDL_TEXTINPUT_TYPE_NUMBER_PASSWORD_VISIBLE = 8 % UInt32

const SDL_Capitalization = UInt32
const SDL_CAPITALIZE_NONE = 0 % UInt32
const SDL_CAPITALIZE_SENTENCES = 1 % UInt32
const SDL_CAPITALIZE_WORDS = 2 % UInt32
const SDL_CAPITALIZE_LETTERS = 3 % UInt32

function SDL_StartTextInputWithProperties(window, props)
    @ccall libsdl3.SDL_StartTextInputWithProperties(window::Ptr{SDL_Window}, props::SDL_PropertiesID)::Bool
end

function SDL_TextInputActive(window)
    @ccall libsdl3.SDL_TextInputActive(window::Ptr{SDL_Window})::Bool
end

function SDL_StopTextInput(window)
    @ccall libsdl3.SDL_StopTextInput(window::Ptr{SDL_Window})::Bool
end

function SDL_ClearComposition(window)
    @ccall libsdl3.SDL_ClearComposition(window::Ptr{SDL_Window})::Bool
end

function SDL_SetTextInputArea(window, rect, cursor)
    @ccall libsdl3.SDL_SetTextInputArea(window::Ptr{SDL_Window}, rect::Ptr{SDL_Rect}, cursor::Cint)::Bool
end

function SDL_GetTextInputArea(window, rect, cursor)
    @ccall libsdl3.SDL_GetTextInputArea(window::Ptr{SDL_Window}, rect::Ptr{SDL_Rect}, cursor::Ptr{Cint})::Bool
end

function SDL_HasScreenKeyboardSupport()
    @ccall libsdl3.SDL_HasScreenKeyboardSupport()::Bool
end

function SDL_ScreenKeyboardShown(window)
    @ccall libsdl3.SDL_ScreenKeyboardShown(window::Ptr{SDL_Window})::Bool
end

mutable struct SDL_SharedObject end

function SDL_LoadObject(sofile)
    @ccall libsdl3.SDL_LoadObject(sofile::Ptr{Cchar})::Ptr{SDL_SharedObject}
end

# typedef void ( * SDL_FunctionPointer ) ( void )
const SDL_FunctionPointer = Ptr{Cvoid}

function SDL_LoadFunction(handle, name)
    @ccall libsdl3.SDL_LoadFunction(handle::Ptr{SDL_SharedObject}, name::Ptr{Cchar})::SDL_FunctionPointer
end

function SDL_UnloadObject(handle)
    @ccall libsdl3.SDL_UnloadObject(handle::Ptr{SDL_SharedObject})::Cvoid
end

struct SDL_Locale
    language::Ptr{Cchar}
    country::Ptr{Cchar}
end

function SDL_GetPreferredLocales(count)
    @ccall libsdl3.SDL_GetPreferredLocales(count::Ptr{Cint})::Ptr{Ptr{SDL_Locale}}
end

const SDL_LogCategory = UInt32
const SDL_LOG_CATEGORY_APPLICATION = 0 % UInt32
const SDL_LOG_CATEGORY_ERROR = 1 % UInt32
const SDL_LOG_CATEGORY_ASSERT = 2 % UInt32
const SDL_LOG_CATEGORY_SYSTEM = 3 % UInt32
const SDL_LOG_CATEGORY_AUDIO = 4 % UInt32
const SDL_LOG_CATEGORY_VIDEO = 5 % UInt32
const SDL_LOG_CATEGORY_RENDER = 6 % UInt32
const SDL_LOG_CATEGORY_INPUT = 7 % UInt32
const SDL_LOG_CATEGORY_TEST = 8 % UInt32
const SDL_LOG_CATEGORY_GPU = 9 % UInt32
const SDL_LOG_CATEGORY_RESERVED2 = 10 % UInt32
const SDL_LOG_CATEGORY_RESERVED3 = 11 % UInt32
const SDL_LOG_CATEGORY_RESERVED4 = 12 % UInt32
const SDL_LOG_CATEGORY_RESERVED5 = 13 % UInt32
const SDL_LOG_CATEGORY_RESERVED6 = 14 % UInt32
const SDL_LOG_CATEGORY_RESERVED7 = 15 % UInt32
const SDL_LOG_CATEGORY_RESERVED8 = 16 % UInt32
const SDL_LOG_CATEGORY_RESERVED9 = 17 % UInt32
const SDL_LOG_CATEGORY_RESERVED10 = 18 % UInt32
const SDL_LOG_CATEGORY_CUSTOM = 19 % UInt32

const SDL_LogPriority = UInt32
const SDL_LOG_PRIORITY_INVALID = 0 % UInt32
const SDL_LOG_PRIORITY_TRACE = 1 % UInt32
const SDL_LOG_PRIORITY_VERBOSE = 2 % UInt32
const SDL_LOG_PRIORITY_DEBUG = 3 % UInt32
const SDL_LOG_PRIORITY_INFO = 4 % UInt32
const SDL_LOG_PRIORITY_WARN = 5 % UInt32
const SDL_LOG_PRIORITY_ERROR = 6 % UInt32
const SDL_LOG_PRIORITY_CRITICAL = 7 % UInt32
const SDL_LOG_PRIORITY_COUNT = 8 % UInt32

function SDL_SetLogPriorities(priority)
    @ccall libsdl3.SDL_SetLogPriorities(priority::SDL_LogPriority)::Cvoid
end

function SDL_SetLogPriority(category, priority)
    @ccall libsdl3.SDL_SetLogPriority(category::Cint, priority::SDL_LogPriority)::Cvoid
end

function SDL_GetLogPriority(category)
    @ccall libsdl3.SDL_GetLogPriority(category::Cint)::SDL_LogPriority
end

function SDL_ResetLogPriorities()
    @ccall libsdl3.SDL_ResetLogPriorities()::Cvoid
end

function SDL_SetLogPriorityPrefix(priority, prefix)
    @ccall libsdl3.SDL_SetLogPriorityPrefix(priority::SDL_LogPriority, prefix::Ptr{Cchar})::Bool
end

# typedef void ( SDLCALL * SDL_LogOutputFunction ) ( void * userdata , int category , SDL_LogPriority priority , const char * message )
const SDL_LogOutputFunction = Ptr{Cvoid}

function SDL_GetDefaultLogOutputFunction()
    @ccall libsdl3.SDL_GetDefaultLogOutputFunction()::SDL_LogOutputFunction
end

function SDL_GetLogOutputFunction(callback, userdata)
    @ccall libsdl3.SDL_GetLogOutputFunction(callback::Ptr{SDL_LogOutputFunction}, userdata::Ptr{Ptr{Cvoid}})::Cvoid
end

function SDL_SetLogOutputFunction(callback, userdata)
    @ccall libsdl3.SDL_SetLogOutputFunction(callback::SDL_LogOutputFunction, userdata::Ptr{Cvoid})::Cvoid
end

const SDL_MessageBoxFlags = Uint32

const SDL_MessageBoxButtonFlags = Uint32

struct SDL_MessageBoxButtonData
    flags::SDL_MessageBoxButtonFlags
    buttonID::Cint
    text::Ptr{Cchar}
end

struct SDL_MessageBoxColor
    r::Uint8
    g::Uint8
    b::Uint8
end

const SDL_MessageBoxColorType = UInt32
const SDL_MESSAGEBOX_COLOR_BACKGROUND = 0 % UInt32
const SDL_MESSAGEBOX_COLOR_TEXT = 1 % UInt32
const SDL_MESSAGEBOX_COLOR_BUTTON_BORDER = 2 % UInt32
const SDL_MESSAGEBOX_COLOR_BUTTON_BACKGROUND = 3 % UInt32
const SDL_MESSAGEBOX_COLOR_BUTTON_SELECTED = 4 % UInt32
const SDL_MESSAGEBOX_COLOR_COUNT = 5 % UInt32

struct SDL_MessageBoxColorScheme
    colors::NTuple{5, SDL_MessageBoxColor}
end

struct SDL_MessageBoxData
    flags::SDL_MessageBoxFlags
    window::Ptr{SDL_Window}
    title::Ptr{Cchar}
    message::Ptr{Cchar}
    numbuttons::Cint
    buttons::Ptr{SDL_MessageBoxButtonData}
    colorScheme::Ptr{SDL_MessageBoxColorScheme}
end

function SDL_ShowMessageBox(messageboxdata, buttonid)
    @ccall libsdl3.SDL_ShowMessageBox(messageboxdata::Ptr{SDL_MessageBoxData}, buttonid::Ptr{Cint})::Bool
end

function SDL_ShowSimpleMessageBox(flags, title, message, window)
    @ccall libsdl3.SDL_ShowSimpleMessageBox(flags::SDL_MessageBoxFlags, title::Ptr{Cchar}, message::Ptr{Cchar}, window::Ptr{SDL_Window})::Bool
end

const SDL_MetalView = Ptr{Cvoid}

function SDL_Metal_CreateView(window)
    @ccall libsdl3.SDL_Metal_CreateView(window::Ptr{SDL_Window})::SDL_MetalView
end

function SDL_Metal_DestroyView(view)
    @ccall libsdl3.SDL_Metal_DestroyView(view::SDL_MetalView)::Cvoid
end

function SDL_Metal_GetLayer(view)
    @ccall libsdl3.SDL_Metal_GetLayer(view::SDL_MetalView)::Ptr{Cvoid}
end

function SDL_OpenURL(url)
    @ccall libsdl3.SDL_OpenURL(url::Ptr{Cchar})::Bool
end

mutable struct SDL_Cursor end

const SDL_SystemCursor = UInt32
const SDL_SYSTEM_CURSOR_DEFAULT = 0 % UInt32
const SDL_SYSTEM_CURSOR_TEXT = 1 % UInt32
const SDL_SYSTEM_CURSOR_WAIT = 2 % UInt32
const SDL_SYSTEM_CURSOR_CROSSHAIR = 3 % UInt32
const SDL_SYSTEM_CURSOR_PROGRESS = 4 % UInt32
const SDL_SYSTEM_CURSOR_NWSE_RESIZE = 5 % UInt32
const SDL_SYSTEM_CURSOR_NESW_RESIZE = 6 % UInt32
const SDL_SYSTEM_CURSOR_EW_RESIZE = 7 % UInt32
const SDL_SYSTEM_CURSOR_NS_RESIZE = 8 % UInt32
const SDL_SYSTEM_CURSOR_MOVE = 9 % UInt32
const SDL_SYSTEM_CURSOR_NOT_ALLOWED = 10 % UInt32
const SDL_SYSTEM_CURSOR_POINTER = 11 % UInt32
const SDL_SYSTEM_CURSOR_NW_RESIZE = 12 % UInt32
const SDL_SYSTEM_CURSOR_N_RESIZE = 13 % UInt32
const SDL_SYSTEM_CURSOR_NE_RESIZE = 14 % UInt32
const SDL_SYSTEM_CURSOR_E_RESIZE = 15 % UInt32
const SDL_SYSTEM_CURSOR_SE_RESIZE = 16 % UInt32
const SDL_SYSTEM_CURSOR_S_RESIZE = 17 % UInt32
const SDL_SYSTEM_CURSOR_SW_RESIZE = 18 % UInt32
const SDL_SYSTEM_CURSOR_W_RESIZE = 19 % UInt32
const SDL_SYSTEM_CURSOR_COUNT = 20 % UInt32

struct SDL_CursorFrameInfo
    surface::Ptr{SDL_Surface}
    duration::Uint32
end

# typedef void ( SDLCALL * SDL_MouseMotionTransformCallback ) ( void * userdata , Uint64 timestamp , SDL_Window * window , SDL_MouseID mouseID , float * x , float * y )
const SDL_MouseMotionTransformCallback = Ptr{Cvoid}

function SDL_HasMouse()
    @ccall libsdl3.SDL_HasMouse()::Bool
end

function SDL_GetMice(count)
    @ccall libsdl3.SDL_GetMice(count::Ptr{Cint})::Ptr{SDL_MouseID}
end

function SDL_GetMouseNameForID(instance_id)
    @ccall libsdl3.SDL_GetMouseNameForID(instance_id::SDL_MouseID)::Ptr{Cchar}
end

function SDL_GetMouseFocus()
    @ccall libsdl3.SDL_GetMouseFocus()::Ptr{SDL_Window}
end

function SDL_GetMouseState(x, y)
    @ccall libsdl3.SDL_GetMouseState(x::Ptr{Cfloat}, y::Ptr{Cfloat})::SDL_MouseButtonFlags
end

function SDL_GetGlobalMouseState(x, y)
    @ccall libsdl3.SDL_GetGlobalMouseState(x::Ptr{Cfloat}, y::Ptr{Cfloat})::SDL_MouseButtonFlags
end

function SDL_GetRelativeMouseState(x, y)
    @ccall libsdl3.SDL_GetRelativeMouseState(x::Ptr{Cfloat}, y::Ptr{Cfloat})::SDL_MouseButtonFlags
end

function SDL_WarpMouseInWindow(window, x, y)
    @ccall libsdl3.SDL_WarpMouseInWindow(window::Ptr{SDL_Window}, x::Cfloat, y::Cfloat)::Cvoid
end

function SDL_WarpMouseGlobal(x, y)
    @ccall libsdl3.SDL_WarpMouseGlobal(x::Cfloat, y::Cfloat)::Bool
end

function SDL_SetRelativeMouseTransform(callback, userdata)
    @ccall libsdl3.SDL_SetRelativeMouseTransform(callback::SDL_MouseMotionTransformCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_SetWindowRelativeMouseMode(window, enabled)
    @ccall libsdl3.SDL_SetWindowRelativeMouseMode(window::Ptr{SDL_Window}, enabled::Bool)::Bool
end

function SDL_GetWindowRelativeMouseMode(window)
    @ccall libsdl3.SDL_GetWindowRelativeMouseMode(window::Ptr{SDL_Window})::Bool
end

function SDL_CaptureMouse(enabled)
    @ccall libsdl3.SDL_CaptureMouse(enabled::Bool)::Bool
end

function SDL_CreateCursor(data, mask, w, h, hot_x, hot_y)
    @ccall libsdl3.SDL_CreateCursor(data::Ptr{Uint8}, mask::Ptr{Uint8}, w::Cint, h::Cint, hot_x::Cint, hot_y::Cint)::Ptr{SDL_Cursor}
end

function SDL_CreateColorCursor(surface, hot_x, hot_y)
    @ccall libsdl3.SDL_CreateColorCursor(surface::Ptr{SDL_Surface}, hot_x::Cint, hot_y::Cint)::Ptr{SDL_Cursor}
end

function SDL_CreateAnimatedCursor(frames, frame_count, hot_x, hot_y)
    @ccall libsdl3.SDL_CreateAnimatedCursor(frames::Ptr{SDL_CursorFrameInfo}, frame_count::Cint, hot_x::Cint, hot_y::Cint)::Ptr{SDL_Cursor}
end

function SDL_CreateSystemCursor(id)
    @ccall libsdl3.SDL_CreateSystemCursor(id::SDL_SystemCursor)::Ptr{SDL_Cursor}
end

function SDL_SetCursor(cursor)
    @ccall libsdl3.SDL_SetCursor(cursor::Ptr{SDL_Cursor})::Bool
end

function SDL_GetCursor()
    @ccall libsdl3.SDL_GetCursor()::Ptr{SDL_Cursor}
end

function SDL_GetDefaultCursor()
    @ccall libsdl3.SDL_GetDefaultCursor()::Ptr{SDL_Cursor}
end

function SDL_DestroyCursor(cursor)
    @ccall libsdl3.SDL_DestroyCursor(cursor::Ptr{SDL_Cursor})::Cvoid
end

function SDL_ShowCursor()
    @ccall libsdl3.SDL_ShowCursor()::Bool
end

function SDL_HideCursor()
    @ccall libsdl3.SDL_HideCursor()::Bool
end

function SDL_CursorVisible()
    @ccall libsdl3.SDL_CursorVisible()::Bool
end

mutable struct SDL_Mutex end

function SDL_CreateMutex()
    @ccall libsdl3.SDL_CreateMutex()::Ptr{SDL_Mutex}
end

function SDL_LockMutex(mutex)
    @ccall libsdl3.SDL_LockMutex(mutex::Ptr{SDL_Mutex})::Cvoid
end

function SDL_TryLockMutex(mutex)
    @ccall libsdl3.SDL_TryLockMutex(mutex::Ptr{SDL_Mutex})::Bool
end

function SDL_UnlockMutex(mutex)
    @ccall libsdl3.SDL_UnlockMutex(mutex::Ptr{SDL_Mutex})::Cvoid
end

function SDL_DestroyMutex(mutex)
    @ccall libsdl3.SDL_DestroyMutex(mutex::Ptr{SDL_Mutex})::Cvoid
end

mutable struct SDL_RWLock end

function SDL_CreateRWLock()
    @ccall libsdl3.SDL_CreateRWLock()::Ptr{SDL_RWLock}
end

function SDL_LockRWLockForReading(rwlock)
    @ccall libsdl3.SDL_LockRWLockForReading(rwlock::Ptr{SDL_RWLock})::Cvoid
end

function SDL_LockRWLockForWriting(rwlock)
    @ccall libsdl3.SDL_LockRWLockForWriting(rwlock::Ptr{SDL_RWLock})::Cvoid
end

function SDL_TryLockRWLockForReading(rwlock)
    @ccall libsdl3.SDL_TryLockRWLockForReading(rwlock::Ptr{SDL_RWLock})::Bool
end

function SDL_TryLockRWLockForWriting(rwlock)
    @ccall libsdl3.SDL_TryLockRWLockForWriting(rwlock::Ptr{SDL_RWLock})::Bool
end

function SDL_UnlockRWLock(rwlock)
    @ccall libsdl3.SDL_UnlockRWLock(rwlock::Ptr{SDL_RWLock})::Cvoid
end

function SDL_DestroyRWLock(rwlock)
    @ccall libsdl3.SDL_DestroyRWLock(rwlock::Ptr{SDL_RWLock})::Cvoid
end

mutable struct SDL_Semaphore end

function SDL_CreateSemaphore(initial_value)
    @ccall libsdl3.SDL_CreateSemaphore(initial_value::Uint32)::Ptr{SDL_Semaphore}
end

function SDL_DestroySemaphore(sem)
    @ccall libsdl3.SDL_DestroySemaphore(sem::Ptr{SDL_Semaphore})::Cvoid
end

function SDL_WaitSemaphore(sem)
    @ccall libsdl3.SDL_WaitSemaphore(sem::Ptr{SDL_Semaphore})::Cvoid
end

function SDL_TryWaitSemaphore(sem)
    @ccall libsdl3.SDL_TryWaitSemaphore(sem::Ptr{SDL_Semaphore})::Bool
end

function SDL_WaitSemaphoreTimeout(sem, timeoutMS)
    @ccall libsdl3.SDL_WaitSemaphoreTimeout(sem::Ptr{SDL_Semaphore}, timeoutMS::Sint32)::Bool
end

function SDL_SignalSemaphore(sem)
    @ccall libsdl3.SDL_SignalSemaphore(sem::Ptr{SDL_Semaphore})::Cvoid
end

function SDL_GetSemaphoreValue(sem)
    @ccall libsdl3.SDL_GetSemaphoreValue(sem::Ptr{SDL_Semaphore})::Uint32
end

mutable struct SDL_Condition end

function SDL_CreateCondition()
    @ccall libsdl3.SDL_CreateCondition()::Ptr{SDL_Condition}
end

function SDL_DestroyCondition(cond)
    @ccall libsdl3.SDL_DestroyCondition(cond::Ptr{SDL_Condition})::Cvoid
end

function SDL_SignalCondition(cond)
    @ccall libsdl3.SDL_SignalCondition(cond::Ptr{SDL_Condition})::Cvoid
end

function SDL_BroadcastCondition(cond)
    @ccall libsdl3.SDL_BroadcastCondition(cond::Ptr{SDL_Condition})::Cvoid
end

function SDL_WaitCondition(cond, mutex)
    @ccall libsdl3.SDL_WaitCondition(cond::Ptr{SDL_Condition}, mutex::Ptr{SDL_Mutex})::Cvoid
end

function SDL_WaitConditionTimeout(cond, mutex, timeoutMS)
    @ccall libsdl3.SDL_WaitConditionTimeout(cond::Ptr{SDL_Condition}, mutex::Ptr{SDL_Mutex}, timeoutMS::Sint32)::Bool
end

const SDL_InitStatus = UInt32
const SDL_INIT_STATUS_UNINITIALIZED = 0 % UInt32
const SDL_INIT_STATUS_INITIALIZING = 1 % UInt32
const SDL_INIT_STATUS_INITIALIZED = 2 % UInt32
const SDL_INIT_STATUS_UNINITIALIZING = 3 % UInt32

const SDL_ThreadID = Uint64

struct SDL_InitState
    status::SDL_AtomicInt
    thread::SDL_ThreadID
    reserved::Ptr{Cvoid}
end

function SDL_ShouldInit(state)
    @ccall libsdl3.SDL_ShouldInit(state::Ptr{SDL_InitState})::Bool
end

function SDL_ShouldQuit(state)
    @ccall libsdl3.SDL_ShouldQuit(state::Ptr{SDL_InitState})::Bool
end

function SDL_SetInitialized(state, initialized)
    @ccall libsdl3.SDL_SetInitialized(state::Ptr{SDL_InitState}, initialized::Bool)::Cvoid
end

function SDL_GetPenDeviceType(instance_id)
    @ccall libsdl3.SDL_GetPenDeviceType(instance_id::SDL_PenID)::SDL_PenDeviceType
end

const SDL_ColorType = UInt32
const SDL_COLOR_TYPE_UNKNOWN = 0 % UInt32
const SDL_COLOR_TYPE_RGB = 1 % UInt32
const SDL_COLOR_TYPE_YCBCR = 2 % UInt32

const SDL_ColorRange = UInt32
const SDL_COLOR_RANGE_UNKNOWN = 0 % UInt32
const SDL_COLOR_RANGE_LIMITED = 1 % UInt32
const SDL_COLOR_RANGE_FULL = 2 % UInt32

const SDL_ChromaLocation = UInt32
const SDL_CHROMA_LOCATION_NONE = 0 % UInt32
const SDL_CHROMA_LOCATION_LEFT = 1 % UInt32
const SDL_CHROMA_LOCATION_CENTER = 2 % UInt32
const SDL_CHROMA_LOCATION_TOPLEFT = 3 % UInt32

const SDL_ColorPrimaries = UInt32
const SDL_COLOR_PRIMARIES_UNKNOWN = 0 % UInt32
const SDL_COLOR_PRIMARIES_BT709 = 1 % UInt32
const SDL_COLOR_PRIMARIES_UNSPECIFIED = 2 % UInt32
const SDL_COLOR_PRIMARIES_BT470M = 4 % UInt32
const SDL_COLOR_PRIMARIES_BT470BG = 5 % UInt32
const SDL_COLOR_PRIMARIES_BT601 = 6 % UInt32
const SDL_COLOR_PRIMARIES_SMPTE240 = 7 % UInt32
const SDL_COLOR_PRIMARIES_GENERIC_FILM = 8 % UInt32
const SDL_COLOR_PRIMARIES_BT2020 = 9 % UInt32
const SDL_COLOR_PRIMARIES_XYZ = 10 % UInt32
const SDL_COLOR_PRIMARIES_SMPTE431 = 11 % UInt32
const SDL_COLOR_PRIMARIES_SMPTE432 = 12 % UInt32
const SDL_COLOR_PRIMARIES_EBU3213 = 22 % UInt32
const SDL_COLOR_PRIMARIES_CUSTOM = 31 % UInt32

const SDL_TransferCharacteristics = UInt32
const SDL_TRANSFER_CHARACTERISTICS_UNKNOWN = 0 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_BT709 = 1 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_UNSPECIFIED = 2 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_GAMMA22 = 4 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_GAMMA28 = 5 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_BT601 = 6 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_SMPTE240 = 7 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_LINEAR = 8 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_LOG100 = 9 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_LOG100_SQRT10 = 10 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_IEC61966 = 11 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_BT1361 = 12 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_SRGB = 13 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_BT2020_10BIT = 14 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_BT2020_12BIT = 15 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_PQ = 16 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_SMPTE428 = 17 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_HLG = 18 % UInt32
const SDL_TRANSFER_CHARACTERISTICS_CUSTOM = 31 % UInt32

const SDL_MatrixCoefficients = UInt32
const SDL_MATRIX_COEFFICIENTS_IDENTITY = 0 % UInt32
const SDL_MATRIX_COEFFICIENTS_BT709 = 1 % UInt32
const SDL_MATRIX_COEFFICIENTS_UNSPECIFIED = 2 % UInt32
const SDL_MATRIX_COEFFICIENTS_FCC = 4 % UInt32
const SDL_MATRIX_COEFFICIENTS_BT470BG = 5 % UInt32
const SDL_MATRIX_COEFFICIENTS_BT601 = 6 % UInt32
const SDL_MATRIX_COEFFICIENTS_SMPTE240 = 7 % UInt32
const SDL_MATRIX_COEFFICIENTS_YCGCO = 8 % UInt32
const SDL_MATRIX_COEFFICIENTS_BT2020_NCL = 9 % UInt32
const SDL_MATRIX_COEFFICIENTS_BT2020_CL = 10 % UInt32
const SDL_MATRIX_COEFFICIENTS_SMPTE2085 = 11 % UInt32
const SDL_MATRIX_COEFFICIENTS_CHROMA_DERIVED_NCL = 12 % UInt32
const SDL_MATRIX_COEFFICIENTS_CHROMA_DERIVED_CL = 13 % UInt32
const SDL_MATRIX_COEFFICIENTS_ICTCP = 14 % UInt32
const SDL_MATRIX_COEFFICIENTS_CUSTOM = 31 % UInt32

const SDL_PixelType = UInt32
const SDL_PIXELTYPE_UNKNOWN = 0 % UInt32
const SDL_PIXELTYPE_INDEX1 = 1 % UInt32
const SDL_PIXELTYPE_INDEX4 = 2 % UInt32
const SDL_PIXELTYPE_INDEX8 = 3 % UInt32
const SDL_PIXELTYPE_PACKED8 = 4 % UInt32
const SDL_PIXELTYPE_PACKED16 = 5 % UInt32
const SDL_PIXELTYPE_PACKED32 = 6 % UInt32
const SDL_PIXELTYPE_ARRAYU8 = 7 % UInt32
const SDL_PIXELTYPE_ARRAYU16 = 8 % UInt32
const SDL_PIXELTYPE_ARRAYU32 = 9 % UInt32
const SDL_PIXELTYPE_ARRAYF16 = 10 % UInt32
const SDL_PIXELTYPE_ARRAYF32 = 11 % UInt32
const SDL_PIXELTYPE_INDEX2 = 12 % UInt32

const SDL_BitmapOrder = UInt32
const SDL_BITMAPORDER_NONE = 0 % UInt32
const SDL_BITMAPORDER_4321 = 1 % UInt32
const SDL_BITMAPORDER_1234 = 2 % UInt32

const SDL_PackedOrder = UInt32
const SDL_PACKEDORDER_NONE = 0 % UInt32
const SDL_PACKEDORDER_XRGB = 1 % UInt32
const SDL_PACKEDORDER_RGBX = 2 % UInt32
const SDL_PACKEDORDER_ARGB = 3 % UInt32
const SDL_PACKEDORDER_RGBA = 4 % UInt32
const SDL_PACKEDORDER_XBGR = 5 % UInt32
const SDL_PACKEDORDER_BGRX = 6 % UInt32
const SDL_PACKEDORDER_ABGR = 7 % UInt32
const SDL_PACKEDORDER_BGRA = 8 % UInt32

const SDL_ArrayOrder = UInt32
const SDL_ARRAYORDER_NONE = 0 % UInt32
const SDL_ARRAYORDER_RGB = 1 % UInt32
const SDL_ARRAYORDER_RGBA = 2 % UInt32
const SDL_ARRAYORDER_ARGB = 3 % UInt32
const SDL_ARRAYORDER_BGR = 4 % UInt32
const SDL_ARRAYORDER_BGRA = 5 % UInt32
const SDL_ARRAYORDER_ABGR = 6 % UInt32

const SDL_PackedLayout = UInt32
const SDL_PACKEDLAYOUT_NONE = 0 % UInt32
const SDL_PACKEDLAYOUT_332 = 1 % UInt32
const SDL_PACKEDLAYOUT_4444 = 2 % UInt32
const SDL_PACKEDLAYOUT_1555 = 3 % UInt32
const SDL_PACKEDLAYOUT_5551 = 4 % UInt32
const SDL_PACKEDLAYOUT_565 = 5 % UInt32
const SDL_PACKEDLAYOUT_8888 = 6 % UInt32
const SDL_PACKEDLAYOUT_2101010 = 7 % UInt32
const SDL_PACKEDLAYOUT_1010102 = 8 % UInt32

struct SDL_Color
    r::Uint8
    g::Uint8
    b::Uint8
    a::Uint8
end

struct SDL_Palette
    ncolors::Cint
    colors::Ptr{SDL_Color}
    version::Uint32
    refcount::Cint
end

struct SDL_PixelFormatDetails
    format::SDL_PixelFormat
    bits_per_pixel::Uint8
    bytes_per_pixel::Uint8
    padding::NTuple{2, Uint8}
    Rmask::Uint32
    Gmask::Uint32
    Bmask::Uint32
    Amask::Uint32
    Rbits::Uint8
    Gbits::Uint8
    Bbits::Uint8
    Abits::Uint8
    Rshift::Uint8
    Gshift::Uint8
    Bshift::Uint8
    Ashift::Uint8
end

function SDL_GetPixelFormatName(format)
    @ccall libsdl3.SDL_GetPixelFormatName(format::SDL_PixelFormat)::Ptr{Cchar}
end

function SDL_GetMasksForPixelFormat(format, bpp, Rmask, Gmask, Bmask, Amask)
    @ccall libsdl3.SDL_GetMasksForPixelFormat(format::SDL_PixelFormat, bpp::Ptr{Cint}, Rmask::Ptr{Uint32}, Gmask::Ptr{Uint32}, Bmask::Ptr{Uint32}, Amask::Ptr{Uint32})::Bool
end

function SDL_GetPixelFormatForMasks(bpp, Rmask, Gmask, Bmask, Amask)
    @ccall libsdl3.SDL_GetPixelFormatForMasks(bpp::Cint, Rmask::Uint32, Gmask::Uint32, Bmask::Uint32, Amask::Uint32)::SDL_PixelFormat
end

function SDL_GetPixelFormatDetails(format)
    @ccall libsdl3.SDL_GetPixelFormatDetails(format::SDL_PixelFormat)::Ptr{SDL_PixelFormatDetails}
end

function SDL_CreatePalette(ncolors)
    @ccall libsdl3.SDL_CreatePalette(ncolors::Cint)::Ptr{SDL_Palette}
end

function SDL_SetPaletteColors(palette, colors, firstcolor, ncolors)
    @ccall libsdl3.SDL_SetPaletteColors(palette::Ptr{SDL_Palette}, colors::Ptr{SDL_Color}, firstcolor::Cint, ncolors::Cint)::Bool
end

function SDL_DestroyPalette(palette)
    @ccall libsdl3.SDL_DestroyPalette(palette::Ptr{SDL_Palette})::Cvoid
end

function SDL_MapRGB(format, palette, r, g, b)
    @ccall libsdl3.SDL_MapRGB(format::Ptr{SDL_PixelFormatDetails}, palette::Ptr{SDL_Palette}, r::Uint8, g::Uint8, b::Uint8)::Uint32
end

function SDL_MapRGBA(format, palette, r, g, b, a)
    @ccall libsdl3.SDL_MapRGBA(format::Ptr{SDL_PixelFormatDetails}, palette::Ptr{SDL_Palette}, r::Uint8, g::Uint8, b::Uint8, a::Uint8)::Uint32
end

function SDL_GetRGB(pixelvalue, format, palette, r, g, b)
    @ccall libsdl3.SDL_GetRGB(pixelvalue::Uint32, format::Ptr{SDL_PixelFormatDetails}, palette::Ptr{SDL_Palette}, r::Ptr{Uint8}, g::Ptr{Uint8}, b::Ptr{Uint8})::Cvoid
end

function SDL_GetRGBA(pixelvalue, format, palette, r, g, b, a)
    @ccall libsdl3.SDL_GetRGBA(pixelvalue::Uint32, format::Ptr{SDL_PixelFormatDetails}, palette::Ptr{SDL_Palette}, r::Ptr{Uint8}, g::Ptr{Uint8}, b::Ptr{Uint8}, a::Ptr{Uint8})::Cvoid
end

function SDL_GetPlatform()
    @ccall libsdl3.SDL_GetPlatform()::Ptr{Cchar}
end

function SDL_GetPowerInfo(seconds, percent)
    @ccall libsdl3.SDL_GetPowerInfo(seconds::Ptr{Cint}, percent::Ptr{Cint})::SDL_PowerState
end

mutable struct SDL_Process end

function SDL_CreateProcess(args, pipe_stdio)
    @ccall libsdl3.SDL_CreateProcess(args::Ptr{Ptr{Cchar}}, pipe_stdio::Bool)::Ptr{SDL_Process}
end

const SDL_ProcessIO = UInt32
const SDL_PROCESS_STDIO_INHERITED = 0 % UInt32
const SDL_PROCESS_STDIO_NULL = 1 % UInt32
const SDL_PROCESS_STDIO_APP = 2 % UInt32
const SDL_PROCESS_STDIO_REDIRECT = 3 % UInt32

function SDL_CreateProcessWithProperties(props)
    @ccall libsdl3.SDL_CreateProcessWithProperties(props::SDL_PropertiesID)::Ptr{SDL_Process}
end

function SDL_GetProcessProperties(process)
    @ccall libsdl3.SDL_GetProcessProperties(process::Ptr{SDL_Process})::SDL_PropertiesID
end

function SDL_ReadProcess(process, datasize, exitcode)
    @ccall libsdl3.SDL_ReadProcess(process::Ptr{SDL_Process}, datasize::Ptr{Csize_t}, exitcode::Ptr{Cint})::Ptr{Cvoid}
end

function SDL_GetProcessInput(process)
    @ccall libsdl3.SDL_GetProcessInput(process::Ptr{SDL_Process})::Ptr{SDL_IOStream}
end

function SDL_GetProcessOutput(process)
    @ccall libsdl3.SDL_GetProcessOutput(process::Ptr{SDL_Process})::Ptr{SDL_IOStream}
end

function SDL_KillProcess(process, force)
    @ccall libsdl3.SDL_KillProcess(process::Ptr{SDL_Process}, force::Bool)::Bool
end

function SDL_WaitProcess(process, block, exitcode)
    @ccall libsdl3.SDL_WaitProcess(process::Ptr{SDL_Process}, block::Bool, exitcode::Ptr{Cint})::Bool
end

function SDL_DestroyProcess(process)
    @ccall libsdl3.SDL_DestroyProcess(process::Ptr{SDL_Process})::Cvoid
end

const SDL_PropertyType = UInt32
const SDL_PROPERTY_TYPE_INVALID = 0 % UInt32
const SDL_PROPERTY_TYPE_POINTER = 1 % UInt32
const SDL_PROPERTY_TYPE_STRING = 2 % UInt32
const SDL_PROPERTY_TYPE_NUMBER = 3 % UInt32
const SDL_PROPERTY_TYPE_FLOAT = 4 % UInt32
const SDL_PROPERTY_TYPE_BOOLEAN = 5 % UInt32

function SDL_GetGlobalProperties()
    @ccall libsdl3.SDL_GetGlobalProperties()::SDL_PropertiesID
end

function SDL_CreateProperties()
    @ccall libsdl3.SDL_CreateProperties()::SDL_PropertiesID
end

function SDL_CopyProperties(src, dst)
    @ccall libsdl3.SDL_CopyProperties(src::SDL_PropertiesID, dst::SDL_PropertiesID)::Bool
end

function SDL_LockProperties(props)
    @ccall libsdl3.SDL_LockProperties(props::SDL_PropertiesID)::Bool
end

function SDL_UnlockProperties(props)
    @ccall libsdl3.SDL_UnlockProperties(props::SDL_PropertiesID)::Cvoid
end

# typedef void ( SDLCALL * SDL_CleanupPropertyCallback ) ( void * userdata , void * value )
const SDL_CleanupPropertyCallback = Ptr{Cvoid}

function SDL_SetPointerPropertyWithCleanup(props, name, value, cleanup, userdata)
    @ccall libsdl3.SDL_SetPointerPropertyWithCleanup(props::SDL_PropertiesID, name::Ptr{Cchar}, value::Ptr{Cvoid}, cleanup::SDL_CleanupPropertyCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_SetPointerProperty(props, name, value)
    @ccall libsdl3.SDL_SetPointerProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, value::Ptr{Cvoid})::Bool
end

function SDL_SetStringProperty(props, name, value)
    @ccall libsdl3.SDL_SetStringProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, value::Ptr{Cchar})::Bool
end

function SDL_SetNumberProperty(props, name, value)
    @ccall libsdl3.SDL_SetNumberProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, value::Sint64)::Bool
end

function SDL_SetFloatProperty(props, name, value)
    @ccall libsdl3.SDL_SetFloatProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, value::Cfloat)::Bool
end

function SDL_SetBooleanProperty(props, name, value)
    @ccall libsdl3.SDL_SetBooleanProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, value::Bool)::Bool
end

function SDL_HasProperty(props, name)
    @ccall libsdl3.SDL_HasProperty(props::SDL_PropertiesID, name::Ptr{Cchar})::Bool
end

function SDL_GetPropertyType(props, name)
    @ccall libsdl3.SDL_GetPropertyType(props::SDL_PropertiesID, name::Ptr{Cchar})::SDL_PropertyType
end

function SDL_GetPointerProperty(props, name, default_value)
    @ccall libsdl3.SDL_GetPointerProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, default_value::Ptr{Cvoid})::Ptr{Cvoid}
end

function SDL_GetStringProperty(props, name, default_value)
    @ccall libsdl3.SDL_GetStringProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, default_value::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_GetNumberProperty(props, name, default_value)
    @ccall libsdl3.SDL_GetNumberProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, default_value::Sint64)::Sint64
end

function SDL_GetFloatProperty(props, name, default_value)
    @ccall libsdl3.SDL_GetFloatProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, default_value::Cfloat)::Cfloat
end

function SDL_GetBooleanProperty(props, name, default_value)
    @ccall libsdl3.SDL_GetBooleanProperty(props::SDL_PropertiesID, name::Ptr{Cchar}, default_value::Bool)::Bool
end

function SDL_ClearProperty(props, name)
    @ccall libsdl3.SDL_ClearProperty(props::SDL_PropertiesID, name::Ptr{Cchar})::Bool
end

# typedef void ( SDLCALL * SDL_EnumeratePropertiesCallback ) ( void * userdata , SDL_PropertiesID props , const char * name )
const SDL_EnumeratePropertiesCallback = Ptr{Cvoid}

function SDL_EnumerateProperties(props, callback, userdata)
    @ccall libsdl3.SDL_EnumerateProperties(props::SDL_PropertiesID, callback::SDL_EnumeratePropertiesCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_DestroyProperties(props)
    @ccall libsdl3.SDL_DestroyProperties(props::SDL_PropertiesID)::Cvoid
end

struct SDL_Point
    x::Cint
    y::Cint
end

struct SDL_FPoint
    x::Cfloat
    y::Cfloat
end

struct SDL_FRect
    x::Cfloat
    y::Cfloat
    w::Cfloat
    h::Cfloat
end

function SDL_RectToFRect(rect, frect)
    @ccall libsdl3.SDL_RectToFRect(rect::Ptr{SDL_Rect}, frect::Ptr{SDL_FRect})::Cvoid
end

function SDL_PointInRect(p, r)
    @ccall libsdl3.SDL_PointInRect(p::Ptr{SDL_Point}, r::Ptr{SDL_Rect})::Bool
end

function SDL_RectEmpty(r)
    @ccall libsdl3.SDL_RectEmpty(r::Ptr{SDL_Rect})::Bool
end

function SDL_RectsEqual(a, b)
    @ccall libsdl3.SDL_RectsEqual(a::Ptr{SDL_Rect}, b::Ptr{SDL_Rect})::Bool
end

function SDL_HasRectIntersection(A, B)
    @ccall libsdl3.SDL_HasRectIntersection(A::Ptr{SDL_Rect}, B::Ptr{SDL_Rect})::Bool
end

function SDL_GetRectIntersection(A, B, result)
    @ccall libsdl3.SDL_GetRectIntersection(A::Ptr{SDL_Rect}, B::Ptr{SDL_Rect}, result::Ptr{SDL_Rect})::Bool
end

function SDL_GetRectUnion(A, B, result)
    @ccall libsdl3.SDL_GetRectUnion(A::Ptr{SDL_Rect}, B::Ptr{SDL_Rect}, result::Ptr{SDL_Rect})::Bool
end

function SDL_GetRectEnclosingPoints(points, count, clip, result)
    @ccall libsdl3.SDL_GetRectEnclosingPoints(points::Ptr{SDL_Point}, count::Cint, clip::Ptr{SDL_Rect}, result::Ptr{SDL_Rect})::Bool
end

function SDL_GetRectAndLineIntersection(rect, X1, Y1, X2, Y2)
    @ccall libsdl3.SDL_GetRectAndLineIntersection(rect::Ptr{SDL_Rect}, X1::Ptr{Cint}, Y1::Ptr{Cint}, X2::Ptr{Cint}, Y2::Ptr{Cint})::Bool
end

function SDL_PointInRectFloat(p, r)
    @ccall libsdl3.SDL_PointInRectFloat(p::Ptr{SDL_FPoint}, r::Ptr{SDL_FRect})::Bool
end

function SDL_RectEmptyFloat(r)
    @ccall libsdl3.SDL_RectEmptyFloat(r::Ptr{SDL_FRect})::Bool
end

function SDL_RectsEqualEpsilon(a, b, epsilon)
    @ccall libsdl3.SDL_RectsEqualEpsilon(a::Ptr{SDL_FRect}, b::Ptr{SDL_FRect}, epsilon::Cfloat)::Bool
end

function SDL_RectsEqualFloat(a, b)
    @ccall libsdl3.SDL_RectsEqualFloat(a::Ptr{SDL_FRect}, b::Ptr{SDL_FRect})::Bool
end

function SDL_HasRectIntersectionFloat(A, B)
    @ccall libsdl3.SDL_HasRectIntersectionFloat(A::Ptr{SDL_FRect}, B::Ptr{SDL_FRect})::Bool
end

function SDL_GetRectIntersectionFloat(A, B, result)
    @ccall libsdl3.SDL_GetRectIntersectionFloat(A::Ptr{SDL_FRect}, B::Ptr{SDL_FRect}, result::Ptr{SDL_FRect})::Bool
end

function SDL_GetRectUnionFloat(A, B, result)
    @ccall libsdl3.SDL_GetRectUnionFloat(A::Ptr{SDL_FRect}, B::Ptr{SDL_FRect}, result::Ptr{SDL_FRect})::Bool
end

function SDL_GetRectEnclosingPointsFloat(points, count, clip, result)
    @ccall libsdl3.SDL_GetRectEnclosingPointsFloat(points::Ptr{SDL_FPoint}, count::Cint, clip::Ptr{SDL_FRect}, result::Ptr{SDL_FRect})::Bool
end

function SDL_GetRectAndLineIntersectionFloat(rect, X1, Y1, X2, Y2)
    @ccall libsdl3.SDL_GetRectAndLineIntersectionFloat(rect::Ptr{SDL_FRect}, X1::Ptr{Cfloat}, Y1::Ptr{Cfloat}, X2::Ptr{Cfloat}, Y2::Ptr{Cfloat})::Bool
end

struct SDL_Vertex
    position::SDL_FPoint
    color::SDL_FColor
    tex_coord::SDL_FPoint
end

const SDL_TextureAccess = UInt32
const SDL_TEXTUREACCESS_STATIC = 0 % UInt32
const SDL_TEXTUREACCESS_STREAMING = 1 % UInt32
const SDL_TEXTUREACCESS_TARGET = 2 % UInt32

const SDL_TextureAddressMode = Int32
const SDL_TEXTURE_ADDRESS_INVALID = -1 % Int32
const SDL_TEXTURE_ADDRESS_AUTO = 0 % Int32
const SDL_TEXTURE_ADDRESS_CLAMP = 1 % Int32
const SDL_TEXTURE_ADDRESS_WRAP = 2 % Int32

const SDL_RendererLogicalPresentation = UInt32
const SDL_LOGICAL_PRESENTATION_DISABLED = 0 % UInt32
const SDL_LOGICAL_PRESENTATION_STRETCH = 1 % UInt32
const SDL_LOGICAL_PRESENTATION_LETTERBOX = 2 % UInt32
const SDL_LOGICAL_PRESENTATION_OVERSCAN = 3 % UInt32
const SDL_LOGICAL_PRESENTATION_INTEGER_SCALE = 4 % UInt32

mutable struct SDL_Renderer end

struct SDL_Texture
    format::SDL_PixelFormat
    w::Cint
    h::Cint
    refcount::Cint
end

function SDL_GetNumRenderDrivers()
    @ccall libsdl3.SDL_GetNumRenderDrivers()::Cint
end

function SDL_GetRenderDriver(index)
    @ccall libsdl3.SDL_GetRenderDriver(index::Cint)::Ptr{Cchar}
end

const SDL_WindowFlags = Uint64

function SDL_CreateWindowAndRenderer(title, width, height, window_flags, window, renderer)
    @ccall libsdl3.SDL_CreateWindowAndRenderer(title::Ptr{Cchar}, width::Cint, height::Cint, window_flags::SDL_WindowFlags, window::Ptr{Ptr{SDL_Window}}, renderer::Ptr{Ptr{SDL_Renderer}})::Bool
end

function SDL_CreateRenderer(window, name)
    @ccall libsdl3.SDL_CreateRenderer(window::Ptr{SDL_Window}, name::Ptr{Cchar})::Ptr{SDL_Renderer}
end

function SDL_CreateRendererWithProperties(props)
    @ccall libsdl3.SDL_CreateRendererWithProperties(props::SDL_PropertiesID)::Ptr{SDL_Renderer}
end

function SDL_CreateGPURenderer(device, window)
    @ccall libsdl3.SDL_CreateGPURenderer(device::Ptr{SDL_GPUDevice}, window::Ptr{SDL_Window})::Ptr{SDL_Renderer}
end

function SDL_GetGPURendererDevice(renderer)
    @ccall libsdl3.SDL_GetGPURendererDevice(renderer::Ptr{SDL_Renderer})::Ptr{SDL_GPUDevice}
end

function SDL_CreateSoftwareRenderer(surface)
    @ccall libsdl3.SDL_CreateSoftwareRenderer(surface::Ptr{SDL_Surface})::Ptr{SDL_Renderer}
end

function SDL_GetRenderer(window)
    @ccall libsdl3.SDL_GetRenderer(window::Ptr{SDL_Window})::Ptr{SDL_Renderer}
end

function SDL_GetRenderWindow(renderer)
    @ccall libsdl3.SDL_GetRenderWindow(renderer::Ptr{SDL_Renderer})::Ptr{SDL_Window}
end

function SDL_GetRendererName(renderer)
    @ccall libsdl3.SDL_GetRendererName(renderer::Ptr{SDL_Renderer})::Ptr{Cchar}
end

function SDL_GetRendererProperties(renderer)
    @ccall libsdl3.SDL_GetRendererProperties(renderer::Ptr{SDL_Renderer})::SDL_PropertiesID
end

function SDL_GetRenderOutputSize(renderer, w, h)
    @ccall libsdl3.SDL_GetRenderOutputSize(renderer::Ptr{SDL_Renderer}, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function SDL_GetCurrentRenderOutputSize(renderer, w, h)
    @ccall libsdl3.SDL_GetCurrentRenderOutputSize(renderer::Ptr{SDL_Renderer}, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function SDL_CreateTexture(renderer, format, access, w, h)
    @ccall libsdl3.SDL_CreateTexture(renderer::Ptr{SDL_Renderer}, format::SDL_PixelFormat, access::SDL_TextureAccess, w::Cint, h::Cint)::Ptr{SDL_Texture}
end

function SDL_CreateTextureFromSurface(renderer, surface)
    @ccall libsdl3.SDL_CreateTextureFromSurface(renderer::Ptr{SDL_Renderer}, surface::Ptr{SDL_Surface})::Ptr{SDL_Texture}
end

function SDL_CreateTextureWithProperties(renderer, props)
    @ccall libsdl3.SDL_CreateTextureWithProperties(renderer::Ptr{SDL_Renderer}, props::SDL_PropertiesID)::Ptr{SDL_Texture}
end

function SDL_GetTextureProperties(texture)
    @ccall libsdl3.SDL_GetTextureProperties(texture::Ptr{SDL_Texture})::SDL_PropertiesID
end

function SDL_GetRendererFromTexture(texture)
    @ccall libsdl3.SDL_GetRendererFromTexture(texture::Ptr{SDL_Texture})::Ptr{SDL_Renderer}
end

function SDL_GetTextureSize(texture, w, h)
    @ccall libsdl3.SDL_GetTextureSize(texture::Ptr{SDL_Texture}, w::Ptr{Cfloat}, h::Ptr{Cfloat})::Bool
end

function SDL_SetTexturePalette(texture, palette)
    @ccall libsdl3.SDL_SetTexturePalette(texture::Ptr{SDL_Texture}, palette::Ptr{SDL_Palette})::Bool
end

function SDL_GetTexturePalette(texture)
    @ccall libsdl3.SDL_GetTexturePalette(texture::Ptr{SDL_Texture})::Ptr{SDL_Palette}
end

function SDL_SetTextureColorMod(texture, r, g, b)
    @ccall libsdl3.SDL_SetTextureColorMod(texture::Ptr{SDL_Texture}, r::Uint8, g::Uint8, b::Uint8)::Bool
end

function SDL_SetTextureColorModFloat(texture, r, g, b)
    @ccall libsdl3.SDL_SetTextureColorModFloat(texture::Ptr{SDL_Texture}, r::Cfloat, g::Cfloat, b::Cfloat)::Bool
end

function SDL_GetTextureColorMod(texture, r, g, b)
    @ccall libsdl3.SDL_GetTextureColorMod(texture::Ptr{SDL_Texture}, r::Ptr{Uint8}, g::Ptr{Uint8}, b::Ptr{Uint8})::Bool
end

function SDL_GetTextureColorModFloat(texture, r, g, b)
    @ccall libsdl3.SDL_GetTextureColorModFloat(texture::Ptr{SDL_Texture}, r::Ptr{Cfloat}, g::Ptr{Cfloat}, b::Ptr{Cfloat})::Bool
end

function SDL_SetTextureAlphaMod(texture, alpha)
    @ccall libsdl3.SDL_SetTextureAlphaMod(texture::Ptr{SDL_Texture}, alpha::Uint8)::Bool
end

function SDL_SetTextureAlphaModFloat(texture, alpha)
    @ccall libsdl3.SDL_SetTextureAlphaModFloat(texture::Ptr{SDL_Texture}, alpha::Cfloat)::Bool
end

function SDL_GetTextureAlphaMod(texture, alpha)
    @ccall libsdl3.SDL_GetTextureAlphaMod(texture::Ptr{SDL_Texture}, alpha::Ptr{Uint8})::Bool
end

function SDL_GetTextureAlphaModFloat(texture, alpha)
    @ccall libsdl3.SDL_GetTextureAlphaModFloat(texture::Ptr{SDL_Texture}, alpha::Ptr{Cfloat})::Bool
end

function SDL_SetTextureBlendMode(texture, blendMode)
    @ccall libsdl3.SDL_SetTextureBlendMode(texture::Ptr{SDL_Texture}, blendMode::SDL_BlendMode)::Bool
end

function SDL_GetTextureBlendMode(texture, blendMode)
    @ccall libsdl3.SDL_GetTextureBlendMode(texture::Ptr{SDL_Texture}, blendMode::Ptr{SDL_BlendMode})::Bool
end

const SDL_ScaleMode = Int32
const SDL_SCALEMODE_INVALID = -1 % Int32
const SDL_SCALEMODE_NEAREST = 0 % Int32
const SDL_SCALEMODE_LINEAR = 1 % Int32
const SDL_SCALEMODE_PIXELART = 2 % Int32

function SDL_SetTextureScaleMode(texture, scaleMode)
    @ccall libsdl3.SDL_SetTextureScaleMode(texture::Ptr{SDL_Texture}, scaleMode::SDL_ScaleMode)::Bool
end

function SDL_GetTextureScaleMode(texture, scaleMode)
    @ccall libsdl3.SDL_GetTextureScaleMode(texture::Ptr{SDL_Texture}, scaleMode::Ptr{SDL_ScaleMode})::Bool
end

function SDL_UpdateTexture(texture, rect, pixels, pitch)
    @ccall libsdl3.SDL_UpdateTexture(texture::Ptr{SDL_Texture}, rect::Ptr{SDL_Rect}, pixels::Ptr{Cvoid}, pitch::Cint)::Bool
end

function SDL_UpdateYUVTexture(texture, rect, Yplane, Ypitch, Uplane, Upitch, Vplane, Vpitch)
    @ccall libsdl3.SDL_UpdateYUVTexture(texture::Ptr{SDL_Texture}, rect::Ptr{SDL_Rect}, Yplane::Ptr{Uint8}, Ypitch::Cint, Uplane::Ptr{Uint8}, Upitch::Cint, Vplane::Ptr{Uint8}, Vpitch::Cint)::Bool
end

function SDL_UpdateNVTexture(texture, rect, Yplane, Ypitch, UVplane, UVpitch)
    @ccall libsdl3.SDL_UpdateNVTexture(texture::Ptr{SDL_Texture}, rect::Ptr{SDL_Rect}, Yplane::Ptr{Uint8}, Ypitch::Cint, UVplane::Ptr{Uint8}, UVpitch::Cint)::Bool
end

function SDL_LockTexture(texture, rect, pixels, pitch)
    @ccall libsdl3.SDL_LockTexture(texture::Ptr{SDL_Texture}, rect::Ptr{SDL_Rect}, pixels::Ptr{Ptr{Cvoid}}, pitch::Ptr{Cint})::Bool
end

function SDL_LockTextureToSurface(texture, rect, surface)
    @ccall libsdl3.SDL_LockTextureToSurface(texture::Ptr{SDL_Texture}, rect::Ptr{SDL_Rect}, surface::Ptr{Ptr{SDL_Surface}})::Bool
end

function SDL_UnlockTexture(texture)
    @ccall libsdl3.SDL_UnlockTexture(texture::Ptr{SDL_Texture})::Cvoid
end

function SDL_SetRenderTarget(renderer, texture)
    @ccall libsdl3.SDL_SetRenderTarget(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture})::Bool
end

function SDL_GetRenderTarget(renderer)
    @ccall libsdl3.SDL_GetRenderTarget(renderer::Ptr{SDL_Renderer})::Ptr{SDL_Texture}
end

function SDL_SetRenderLogicalPresentation(renderer, w, h, mode)
    @ccall libsdl3.SDL_SetRenderLogicalPresentation(renderer::Ptr{SDL_Renderer}, w::Cint, h::Cint, mode::SDL_RendererLogicalPresentation)::Bool
end

function SDL_GetRenderLogicalPresentation(renderer, w, h, mode)
    @ccall libsdl3.SDL_GetRenderLogicalPresentation(renderer::Ptr{SDL_Renderer}, w::Ptr{Cint}, h::Ptr{Cint}, mode::Ptr{SDL_RendererLogicalPresentation})::Bool
end

function SDL_GetRenderLogicalPresentationRect(renderer, rect)
    @ccall libsdl3.SDL_GetRenderLogicalPresentationRect(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_FRect})::Bool
end

function SDL_RenderCoordinatesFromWindow(renderer, window_x, window_y, x, y)
    @ccall libsdl3.SDL_RenderCoordinatesFromWindow(renderer::Ptr{SDL_Renderer}, window_x::Cfloat, window_y::Cfloat, x::Ptr{Cfloat}, y::Ptr{Cfloat})::Bool
end

function SDL_RenderCoordinatesToWindow(renderer, x, y, window_x, window_y)
    @ccall libsdl3.SDL_RenderCoordinatesToWindow(renderer::Ptr{SDL_Renderer}, x::Cfloat, y::Cfloat, window_x::Ptr{Cfloat}, window_y::Ptr{Cfloat})::Bool
end

function SDL_ConvertEventToRenderCoordinates(renderer, event)
    @ccall libsdl3.SDL_ConvertEventToRenderCoordinates(renderer::Ptr{SDL_Renderer}, event::Ptr{SDL_Event})::Bool
end

function SDL_SetRenderViewport(renderer, rect)
    @ccall libsdl3.SDL_SetRenderViewport(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_GetRenderViewport(renderer, rect)
    @ccall libsdl3.SDL_GetRenderViewport(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_RenderViewportSet(renderer)
    @ccall libsdl3.SDL_RenderViewportSet(renderer::Ptr{SDL_Renderer})::Bool
end

function SDL_GetRenderSafeArea(renderer, rect)
    @ccall libsdl3.SDL_GetRenderSafeArea(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_SetRenderClipRect(renderer, rect)
    @ccall libsdl3.SDL_SetRenderClipRect(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_GetRenderClipRect(renderer, rect)
    @ccall libsdl3.SDL_GetRenderClipRect(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_RenderClipEnabled(renderer)
    @ccall libsdl3.SDL_RenderClipEnabled(renderer::Ptr{SDL_Renderer})::Bool
end

function SDL_SetRenderScale(renderer, scaleX, scaleY)
    @ccall libsdl3.SDL_SetRenderScale(renderer::Ptr{SDL_Renderer}, scaleX::Cfloat, scaleY::Cfloat)::Bool
end

function SDL_GetRenderScale(renderer, scaleX, scaleY)
    @ccall libsdl3.SDL_GetRenderScale(renderer::Ptr{SDL_Renderer}, scaleX::Ptr{Cfloat}, scaleY::Ptr{Cfloat})::Bool
end

function SDL_SetRenderDrawColor(renderer, r, g, b, a)
    @ccall libsdl3.SDL_SetRenderDrawColor(renderer::Ptr{SDL_Renderer}, r::Uint8, g::Uint8, b::Uint8, a::Uint8)::Bool
end

function SDL_SetRenderDrawColorFloat(renderer, r, g, b, a)
    @ccall libsdl3.SDL_SetRenderDrawColorFloat(renderer::Ptr{SDL_Renderer}, r::Cfloat, g::Cfloat, b::Cfloat, a::Cfloat)::Bool
end

function SDL_GetRenderDrawColor(renderer, r, g, b, a)
    @ccall libsdl3.SDL_GetRenderDrawColor(renderer::Ptr{SDL_Renderer}, r::Ptr{Uint8}, g::Ptr{Uint8}, b::Ptr{Uint8}, a::Ptr{Uint8})::Bool
end

function SDL_GetRenderDrawColorFloat(renderer, r, g, b, a)
    @ccall libsdl3.SDL_GetRenderDrawColorFloat(renderer::Ptr{SDL_Renderer}, r::Ptr{Cfloat}, g::Ptr{Cfloat}, b::Ptr{Cfloat}, a::Ptr{Cfloat})::Bool
end

function SDL_SetRenderColorScale(renderer, scale)
    @ccall libsdl3.SDL_SetRenderColorScale(renderer::Ptr{SDL_Renderer}, scale::Cfloat)::Bool
end

function SDL_GetRenderColorScale(renderer, scale)
    @ccall libsdl3.SDL_GetRenderColorScale(renderer::Ptr{SDL_Renderer}, scale::Ptr{Cfloat})::Bool
end

function SDL_SetRenderDrawBlendMode(renderer, blendMode)
    @ccall libsdl3.SDL_SetRenderDrawBlendMode(renderer::Ptr{SDL_Renderer}, blendMode::SDL_BlendMode)::Bool
end

function SDL_GetRenderDrawBlendMode(renderer, blendMode)
    @ccall libsdl3.SDL_GetRenderDrawBlendMode(renderer::Ptr{SDL_Renderer}, blendMode::Ptr{SDL_BlendMode})::Bool
end

function SDL_RenderClear(renderer)
    @ccall libsdl3.SDL_RenderClear(renderer::Ptr{SDL_Renderer})::Bool
end

function SDL_RenderPoint(renderer, x, y)
    @ccall libsdl3.SDL_RenderPoint(renderer::Ptr{SDL_Renderer}, x::Cfloat, y::Cfloat)::Bool
end

function SDL_RenderPoints(renderer, points, count)
    @ccall libsdl3.SDL_RenderPoints(renderer::Ptr{SDL_Renderer}, points::Ptr{SDL_FPoint}, count::Cint)::Bool
end

function SDL_RenderLine(renderer, x1, y1, x2, y2)
    @ccall libsdl3.SDL_RenderLine(renderer::Ptr{SDL_Renderer}, x1::Cfloat, y1::Cfloat, x2::Cfloat, y2::Cfloat)::Bool
end

function SDL_RenderLines(renderer, points, count)
    @ccall libsdl3.SDL_RenderLines(renderer::Ptr{SDL_Renderer}, points::Ptr{SDL_FPoint}, count::Cint)::Bool
end

function SDL_RenderRect(renderer, rect)
    @ccall libsdl3.SDL_RenderRect(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_FRect})::Bool
end

function SDL_RenderRects(renderer, rects, count)
    @ccall libsdl3.SDL_RenderRects(renderer::Ptr{SDL_Renderer}, rects::Ptr{SDL_FRect}, count::Cint)::Bool
end

function SDL_RenderFillRect(renderer, rect)
    @ccall libsdl3.SDL_RenderFillRect(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_FRect})::Bool
end

function SDL_RenderFillRects(renderer, rects, count)
    @ccall libsdl3.SDL_RenderFillRects(renderer::Ptr{SDL_Renderer}, rects::Ptr{SDL_FRect}, count::Cint)::Bool
end

function SDL_RenderTexture(renderer, texture, srcrect, dstrect)
    @ccall libsdl3.SDL_RenderTexture(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect}, dstrect::Ptr{SDL_FRect})::Bool
end

function SDL_RenderTextureRotated(renderer, texture, srcrect, dstrect, angle, center, flip)
    @ccall libsdl3.SDL_RenderTextureRotated(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect}, dstrect::Ptr{SDL_FRect}, angle::Cdouble, center::Ptr{SDL_FPoint}, flip::SDL_FlipMode)::Bool
end

function SDL_RenderTextureAffine(renderer, texture, srcrect, origin, right, down)
    @ccall libsdl3.SDL_RenderTextureAffine(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect}, origin::Ptr{SDL_FPoint}, right::Ptr{SDL_FPoint}, down::Ptr{SDL_FPoint})::Bool
end

function SDL_RenderTextureTiled(renderer, texture, srcrect, scale, dstrect)
    @ccall libsdl3.SDL_RenderTextureTiled(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect}, scale::Cfloat, dstrect::Ptr{SDL_FRect})::Bool
end

function SDL_RenderTexture9Grid(renderer, texture, srcrect, left_width, right_width, top_height, bottom_height, scale, dstrect)
    @ccall libsdl3.SDL_RenderTexture9Grid(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect}, left_width::Cfloat, right_width::Cfloat, top_height::Cfloat, bottom_height::Cfloat, scale::Cfloat, dstrect::Ptr{SDL_FRect})::Bool
end

function SDL_RenderTexture9GridTiled(renderer, texture, srcrect, left_width, right_width, top_height, bottom_height, scale, dstrect, tileScale)
    @ccall libsdl3.SDL_RenderTexture9GridTiled(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect}, left_width::Cfloat, right_width::Cfloat, top_height::Cfloat, bottom_height::Cfloat, scale::Cfloat, dstrect::Ptr{SDL_FRect}, tileScale::Cfloat)::Bool
end

function SDL_RenderGeometry(renderer, texture, vertices, num_vertices, indices, num_indices)
    @ccall libsdl3.SDL_RenderGeometry(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, vertices::Ptr{SDL_Vertex}, num_vertices::Cint, indices::Ptr{Cint}, num_indices::Cint)::Bool
end

function SDL_RenderGeometryRaw(renderer, texture, xy, xy_stride, color, color_stride, uv, uv_stride, num_vertices, indices, num_indices, size_indices)
    @ccall libsdl3.SDL_RenderGeometryRaw(renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, xy::Ptr{Cfloat}, xy_stride::Cint, color::Ptr{SDL_FColor}, color_stride::Cint, uv::Ptr{Cfloat}, uv_stride::Cint, num_vertices::Cint, indices::Ptr{Cvoid}, num_indices::Cint, size_indices::Cint)::Bool
end

function SDL_SetRenderTextureAddressMode(renderer, u_mode, v_mode)
    @ccall libsdl3.SDL_SetRenderTextureAddressMode(renderer::Ptr{SDL_Renderer}, u_mode::SDL_TextureAddressMode, v_mode::SDL_TextureAddressMode)::Bool
end

function SDL_GetRenderTextureAddressMode(renderer, u_mode, v_mode)
    @ccall libsdl3.SDL_GetRenderTextureAddressMode(renderer::Ptr{SDL_Renderer}, u_mode::Ptr{SDL_TextureAddressMode}, v_mode::Ptr{SDL_TextureAddressMode})::Bool
end

function SDL_RenderReadPixels(renderer, rect)
    @ccall libsdl3.SDL_RenderReadPixels(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect})::Ptr{SDL_Surface}
end

function SDL_RenderPresent(renderer)
    @ccall libsdl3.SDL_RenderPresent(renderer::Ptr{SDL_Renderer})::Bool
end

function SDL_DestroyTexture(texture)
    @ccall libsdl3.SDL_DestroyTexture(texture::Ptr{SDL_Texture})::Cvoid
end

function SDL_DestroyRenderer(renderer)
    @ccall libsdl3.SDL_DestroyRenderer(renderer::Ptr{SDL_Renderer})::Cvoid
end

function SDL_FlushRenderer(renderer)
    @ccall libsdl3.SDL_FlushRenderer(renderer::Ptr{SDL_Renderer})::Bool
end

function SDL_GetRenderMetalLayer(renderer)
    @ccall libsdl3.SDL_GetRenderMetalLayer(renderer::Ptr{SDL_Renderer})::Ptr{Cvoid}
end

function SDL_GetRenderMetalCommandEncoder(renderer)
    @ccall libsdl3.SDL_GetRenderMetalCommandEncoder(renderer::Ptr{SDL_Renderer})::Ptr{Cvoid}
end

function SDL_AddVulkanRenderSemaphores(renderer, wait_stage_mask, wait_semaphore, signal_semaphore)
    @ccall libsdl3.SDL_AddVulkanRenderSemaphores(renderer::Ptr{SDL_Renderer}, wait_stage_mask::Uint32, wait_semaphore::Sint64, signal_semaphore::Sint64)::Bool
end

function SDL_SetRenderVSync(renderer, vsync)
    @ccall libsdl3.SDL_SetRenderVSync(renderer::Ptr{SDL_Renderer}, vsync::Cint)::Bool
end

function SDL_GetRenderVSync(renderer, vsync)
    @ccall libsdl3.SDL_GetRenderVSync(renderer::Ptr{SDL_Renderer}, vsync::Ptr{Cint})::Bool
end

function SDL_RenderDebugText(renderer, x, y, str)
    @ccall libsdl3.SDL_RenderDebugText(renderer::Ptr{SDL_Renderer}, x::Cfloat, y::Cfloat, str::Ptr{Cchar})::Bool
end

function SDL_SetDefaultTextureScaleMode(renderer, scale_mode)
    @ccall libsdl3.SDL_SetDefaultTextureScaleMode(renderer::Ptr{SDL_Renderer}, scale_mode::SDL_ScaleMode)::Bool
end

function SDL_GetDefaultTextureScaleMode(renderer, scale_mode)
    @ccall libsdl3.SDL_GetDefaultTextureScaleMode(renderer::Ptr{SDL_Renderer}, scale_mode::Ptr{SDL_ScaleMode})::Bool
end

struct SDL_GPURenderStateCreateInfo
    fragment_shader::Ptr{SDL_GPUShader}
    num_sampler_bindings::Sint32
    sampler_bindings::Ptr{SDL_GPUTextureSamplerBinding}
    num_storage_textures::Sint32
    storage_textures::Ptr{Ptr{SDL_GPUTexture}}
    num_storage_buffers::Sint32
    storage_buffers::Ptr{Ptr{SDL_GPUBuffer}}
    props::SDL_PropertiesID
end

mutable struct SDL_GPURenderState end

function SDL_CreateGPURenderState(renderer, createinfo)
    @ccall libsdl3.SDL_CreateGPURenderState(renderer::Ptr{SDL_Renderer}, createinfo::Ptr{SDL_GPURenderStateCreateInfo})::Ptr{SDL_GPURenderState}
end

function SDL_SetGPURenderStateFragmentUniforms(state, slot_index, data, length)
    @ccall libsdl3.SDL_SetGPURenderStateFragmentUniforms(state::Ptr{SDL_GPURenderState}, slot_index::Uint32, data::Ptr{Cvoid}, length::Uint32)::Bool
end

function SDL_SetGPURenderState(renderer, state)
    @ccall libsdl3.SDL_SetGPURenderState(renderer::Ptr{SDL_Renderer}, state::Ptr{SDL_GPURenderState})::Bool
end

function SDL_DestroyGPURenderState(state)
    @ccall libsdl3.SDL_DestroyGPURenderState(state::Ptr{SDL_GPURenderState})::Cvoid
end

mutable struct SDL_Sensor end

function SDL_GetSensors(count)
    @ccall libsdl3.SDL_GetSensors(count::Ptr{Cint})::Ptr{SDL_SensorID}
end

function SDL_GetSensorNameForID(instance_id)
    @ccall libsdl3.SDL_GetSensorNameForID(instance_id::SDL_SensorID)::Ptr{Cchar}
end

function SDL_GetSensorTypeForID(instance_id)
    @ccall libsdl3.SDL_GetSensorTypeForID(instance_id::SDL_SensorID)::SDL_SensorType
end

function SDL_GetSensorNonPortableTypeForID(instance_id)
    @ccall libsdl3.SDL_GetSensorNonPortableTypeForID(instance_id::SDL_SensorID)::Cint
end

function SDL_OpenSensor(instance_id)
    @ccall libsdl3.SDL_OpenSensor(instance_id::SDL_SensorID)::Ptr{SDL_Sensor}
end

function SDL_GetSensorFromID(instance_id)
    @ccall libsdl3.SDL_GetSensorFromID(instance_id::SDL_SensorID)::Ptr{SDL_Sensor}
end

function SDL_GetSensorProperties(sensor)
    @ccall libsdl3.SDL_GetSensorProperties(sensor::Ptr{SDL_Sensor})::SDL_PropertiesID
end

function SDL_GetSensorName(sensor)
    @ccall libsdl3.SDL_GetSensorName(sensor::Ptr{SDL_Sensor})::Ptr{Cchar}
end

function SDL_GetSensorType(sensor)
    @ccall libsdl3.SDL_GetSensorType(sensor::Ptr{SDL_Sensor})::SDL_SensorType
end

function SDL_GetSensorNonPortableType(sensor)
    @ccall libsdl3.SDL_GetSensorNonPortableType(sensor::Ptr{SDL_Sensor})::Cint
end

function SDL_GetSensorID(sensor)
    @ccall libsdl3.SDL_GetSensorID(sensor::Ptr{SDL_Sensor})::SDL_SensorID
end

function SDL_GetSensorData(sensor, data, num_values)
    @ccall libsdl3.SDL_GetSensorData(sensor::Ptr{SDL_Sensor}, data::Ptr{Cfloat}, num_values::Cint)::Bool
end

function SDL_CloseSensor(sensor)
    @ccall libsdl3.SDL_CloseSensor(sensor::Ptr{SDL_Sensor})::Cvoid
end

function SDL_UpdateSensors()
    @ccall libsdl3.SDL_UpdateSensors()::Cvoid
end

function SDL_iconv_string(tocode, fromcode, inbuf, inbytesleft)
    @ccall libsdl3.SDL_iconv_string(tocode::Ptr{Cchar}, fromcode::Ptr{Cchar}, inbuf::Ptr{Cchar}, inbytesleft::Csize_t)::Ptr{Cchar}
end

function SDL_strlen(str)
    @ccall libsdl3.SDL_strlen(str::Ptr{Cchar})::Csize_t
end

function SDL_wcslen(wstr)
    @ccall libsdl3.SDL_wcslen(wstr::Ptr{Cwchar_t})::Csize_t
end

function SDL_size_mul_check_overflow_builtin(a, b, ret)
    @ccall libsdl3.SDL_size_mul_check_overflow_builtin(a::Csize_t, b::Csize_t, ret::Ptr{Csize_t})::Bool
end

function SDL_size_add_check_overflow_builtin(a, b, ret)
    @ccall libsdl3.SDL_size_add_check_overflow_builtin(a::Csize_t, b::Csize_t, ret::Ptr{Csize_t})::Bool
end

struct SDL_alignment_test
    a::Uint8
    b::Ptr{Cvoid}
end

const SDL_DUMMY_ENUM = UInt32
const DUMMY_ENUM_VALUE = 0 % UInt32

function SDL_malloc(size)
    @ccall libsdl3.SDL_malloc(size::Csize_t)::Ptr{Cvoid}
end

function SDL_calloc(nmemb, size)
    @ccall libsdl3.SDL_calloc(nmemb::Csize_t, size::Csize_t)::Ptr{Cvoid}
end

function SDL_realloc(mem, size)
    @ccall libsdl3.SDL_realloc(mem::Ptr{Cvoid}, size::Csize_t)::Ptr{Cvoid}
end

function SDL_free(mem)
    @ccall libsdl3.SDL_free(mem::Ptr{Cvoid})::Cvoid
end

# typedef void * ( SDLCALL * SDL_malloc_func ) ( size_t size )
const SDL_malloc_func = Ptr{Cvoid}

# typedef void * ( SDLCALL * SDL_calloc_func ) ( size_t nmemb , size_t size )
const SDL_calloc_func = Ptr{Cvoid}

# typedef void * ( SDLCALL * SDL_realloc_func ) ( void * mem , size_t size )
const SDL_realloc_func = Ptr{Cvoid}

# typedef void ( SDLCALL * SDL_free_func ) ( void * mem )
const SDL_free_func = Ptr{Cvoid}

function SDL_GetOriginalMemoryFunctions(malloc_func, calloc_func, realloc_func, free_func)
    @ccall libsdl3.SDL_GetOriginalMemoryFunctions(malloc_func::Ptr{SDL_malloc_func}, calloc_func::Ptr{SDL_calloc_func}, realloc_func::Ptr{SDL_realloc_func}, free_func::Ptr{SDL_free_func})::Cvoid
end

function SDL_GetMemoryFunctions(malloc_func, calloc_func, realloc_func, free_func)
    @ccall libsdl3.SDL_GetMemoryFunctions(malloc_func::Ptr{SDL_malloc_func}, calloc_func::Ptr{SDL_calloc_func}, realloc_func::Ptr{SDL_realloc_func}, free_func::Ptr{SDL_free_func})::Cvoid
end

function SDL_SetMemoryFunctions(malloc_func, calloc_func, realloc_func, free_func)
    @ccall libsdl3.SDL_SetMemoryFunctions(malloc_func::SDL_malloc_func, calloc_func::SDL_calloc_func, realloc_func::SDL_realloc_func, free_func::SDL_free_func)::Bool
end

function SDL_aligned_alloc(alignment, size)
    @ccall libsdl3.SDL_aligned_alloc(alignment::Csize_t, size::Csize_t)::Ptr{Cvoid}
end

function SDL_aligned_free(mem)
    @ccall libsdl3.SDL_aligned_free(mem::Ptr{Cvoid})::Cvoid
end

function SDL_GetNumAllocations()
    @ccall libsdl3.SDL_GetNumAllocations()::Cint
end

mutable struct SDL_Environment end

function SDL_GetEnvironment()
    @ccall libsdl3.SDL_GetEnvironment()::Ptr{SDL_Environment}
end

function SDL_CreateEnvironment(populated)
    @ccall libsdl3.SDL_CreateEnvironment(populated::Bool)::Ptr{SDL_Environment}
end

function SDL_GetEnvironmentVariable(env, name)
    @ccall libsdl3.SDL_GetEnvironmentVariable(env::Ptr{SDL_Environment}, name::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_GetEnvironmentVariables(env)
    @ccall libsdl3.SDL_GetEnvironmentVariables(env::Ptr{SDL_Environment})::Ptr{Ptr{Cchar}}
end

function SDL_SetEnvironmentVariable(env, name, value, overwrite)
    @ccall libsdl3.SDL_SetEnvironmentVariable(env::Ptr{SDL_Environment}, name::Ptr{Cchar}, value::Ptr{Cchar}, overwrite::Bool)::Bool
end

function SDL_UnsetEnvironmentVariable(env, name)
    @ccall libsdl3.SDL_UnsetEnvironmentVariable(env::Ptr{SDL_Environment}, name::Ptr{Cchar})::Bool
end

function SDL_DestroyEnvironment(env)
    @ccall libsdl3.SDL_DestroyEnvironment(env::Ptr{SDL_Environment})::Cvoid
end

function SDL_getenv(name)
    @ccall libsdl3.SDL_getenv(name::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_getenv_unsafe(name)
    @ccall libsdl3.SDL_getenv_unsafe(name::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_setenv_unsafe(name, value, overwrite)
    @ccall libsdl3.SDL_setenv_unsafe(name::Ptr{Cchar}, value::Ptr{Cchar}, overwrite::Cint)::Cint
end

function SDL_unsetenv_unsafe(name)
    @ccall libsdl3.SDL_unsetenv_unsafe(name::Ptr{Cchar})::Cint
end

# typedef int ( SDLCALL * SDL_CompareCallback ) ( const void * a , const void * b )
const SDL_CompareCallback = Ptr{Cvoid}

function SDL_qsort(base, nmemb, size, compare)
    @ccall libsdl3.SDL_qsort(base::Ptr{Cvoid}, nmemb::Csize_t, size::Csize_t, compare::SDL_CompareCallback)::Cvoid
end

function SDL_bsearch(key, base, nmemb, size, compare)
    @ccall libsdl3.SDL_bsearch(key::Ptr{Cvoid}, base::Ptr{Cvoid}, nmemb::Csize_t, size::Csize_t, compare::SDL_CompareCallback)::Ptr{Cvoid}
end

# typedef int ( SDLCALL * SDL_CompareCallback_r ) ( void * userdata , const void * a , const void * b )
const SDL_CompareCallback_r = Ptr{Cvoid}

function SDL_qsort_r(base, nmemb, size, compare, userdata)
    @ccall libsdl3.SDL_qsort_r(base::Ptr{Cvoid}, nmemb::Csize_t, size::Csize_t, compare::SDL_CompareCallback_r, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_bsearch_r(key, base, nmemb, size, compare, userdata)
    @ccall libsdl3.SDL_bsearch_r(key::Ptr{Cvoid}, base::Ptr{Cvoid}, nmemb::Csize_t, size::Csize_t, compare::SDL_CompareCallback_r, userdata::Ptr{Cvoid})::Ptr{Cvoid}
end

function SDL_abs(x)
    @ccall libsdl3.SDL_abs(x::Cint)::Cint
end

function SDL_isalpha(x)
    @ccall libsdl3.SDL_isalpha(x::Cint)::Cint
end

function SDL_isalnum(x)
    @ccall libsdl3.SDL_isalnum(x::Cint)::Cint
end

function SDL_isblank(x)
    @ccall libsdl3.SDL_isblank(x::Cint)::Cint
end

function SDL_iscntrl(x)
    @ccall libsdl3.SDL_iscntrl(x::Cint)::Cint
end

function SDL_isdigit(x)
    @ccall libsdl3.SDL_isdigit(x::Cint)::Cint
end

function SDL_isxdigit(x)
    @ccall libsdl3.SDL_isxdigit(x::Cint)::Cint
end

function SDL_ispunct(x)
    @ccall libsdl3.SDL_ispunct(x::Cint)::Cint
end

function SDL_isspace(x)
    @ccall libsdl3.SDL_isspace(x::Cint)::Cint
end

function SDL_isupper(x)
    @ccall libsdl3.SDL_isupper(x::Cint)::Cint
end

function SDL_islower(x)
    @ccall libsdl3.SDL_islower(x::Cint)::Cint
end

function SDL_isprint(x)
    @ccall libsdl3.SDL_isprint(x::Cint)::Cint
end

function SDL_isgraph(x)
    @ccall libsdl3.SDL_isgraph(x::Cint)::Cint
end

function SDL_toupper(x)
    @ccall libsdl3.SDL_toupper(x::Cint)::Cint
end

function SDL_tolower(x)
    @ccall libsdl3.SDL_tolower(x::Cint)::Cint
end

function SDL_crc16(crc, data, len)
    @ccall libsdl3.SDL_crc16(crc::Uint16, data::Ptr{Cvoid}, len::Csize_t)::Uint16
end

function SDL_crc32(crc, data, len)
    @ccall libsdl3.SDL_crc32(crc::Uint32, data::Ptr{Cvoid}, len::Csize_t)::Uint32
end

function SDL_murmur3_32(data, len, seed)
    @ccall libsdl3.SDL_murmur3_32(data::Ptr{Cvoid}, len::Csize_t, seed::Uint32)::Uint32
end

function SDL_memset4(dst, val, dwords)
    @ccall libsdl3.SDL_memset4(dst::Ptr{Cvoid}, val::Uint32, dwords::Csize_t)::Ptr{Cvoid}
end

function SDL_memcmp(s1, s2, len)
    @ccall libsdl3.SDL_memcmp(s1::Ptr{Cvoid}, s2::Ptr{Cvoid}, len::Csize_t)::Cint
end

function SDL_wcsnlen(wstr, maxlen)
    @ccall libsdl3.SDL_wcsnlen(wstr::Ptr{Cwchar_t}, maxlen::Csize_t)::Csize_t
end

function SDL_wcslcpy(dst, src, maxlen)
    @ccall libsdl3.SDL_wcslcpy(dst::Ptr{Cwchar_t}, src::Ptr{Cwchar_t}, maxlen::Csize_t)::Csize_t
end

function SDL_wcslcat(dst, src, maxlen)
    @ccall libsdl3.SDL_wcslcat(dst::Ptr{Cwchar_t}, src::Ptr{Cwchar_t}, maxlen::Csize_t)::Csize_t
end

function SDL_wcsdup(wstr)
    @ccall libsdl3.SDL_wcsdup(wstr::Ptr{Cwchar_t})::Ptr{Cwchar_t}
end

function SDL_wcsstr(haystack, needle)
    @ccall libsdl3.SDL_wcsstr(haystack::Ptr{Cwchar_t}, needle::Ptr{Cwchar_t})::Ptr{Cwchar_t}
end

function SDL_wcsnstr(haystack, needle, maxlen)
    @ccall libsdl3.SDL_wcsnstr(haystack::Ptr{Cwchar_t}, needle::Ptr{Cwchar_t}, maxlen::Csize_t)::Ptr{Cwchar_t}
end

function SDL_wcscmp(str1, str2)
    @ccall libsdl3.SDL_wcscmp(str1::Ptr{Cwchar_t}, str2::Ptr{Cwchar_t})::Cint
end

function SDL_wcsncmp(str1, str2, maxlen)
    @ccall libsdl3.SDL_wcsncmp(str1::Ptr{Cwchar_t}, str2::Ptr{Cwchar_t}, maxlen::Csize_t)::Cint
end

function SDL_wcscasecmp(str1, str2)
    @ccall libsdl3.SDL_wcscasecmp(str1::Ptr{Cwchar_t}, str2::Ptr{Cwchar_t})::Cint
end

function SDL_wcsncasecmp(str1, str2, maxlen)
    @ccall libsdl3.SDL_wcsncasecmp(str1::Ptr{Cwchar_t}, str2::Ptr{Cwchar_t}, maxlen::Csize_t)::Cint
end

function SDL_wcstol(str, endp, base)
    @ccall libsdl3.SDL_wcstol(str::Ptr{Cwchar_t}, endp::Ptr{Ptr{Cwchar_t}}, base::Cint)::Clong
end

function SDL_strnlen(str, maxlen)
    @ccall libsdl3.SDL_strnlen(str::Ptr{Cchar}, maxlen::Csize_t)::Csize_t
end

function SDL_strlcpy(dst, src, maxlen)
    @ccall libsdl3.SDL_strlcpy(dst::Ptr{Cchar}, src::Ptr{Cchar}, maxlen::Csize_t)::Csize_t
end

function SDL_utf8strlcpy(dst, src, dst_bytes)
    @ccall libsdl3.SDL_utf8strlcpy(dst::Ptr{Cchar}, src::Ptr{Cchar}, dst_bytes::Csize_t)::Csize_t
end

function SDL_strlcat(dst, src, maxlen)
    @ccall libsdl3.SDL_strlcat(dst::Ptr{Cchar}, src::Ptr{Cchar}, maxlen::Csize_t)::Csize_t
end

function SDL_strdup(str)
    @ccall libsdl3.SDL_strdup(str::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_strndup(str, maxlen)
    @ccall libsdl3.SDL_strndup(str::Ptr{Cchar}, maxlen::Csize_t)::Ptr{Cchar}
end

function SDL_strrev(str)
    @ccall libsdl3.SDL_strrev(str::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_strupr(str)
    @ccall libsdl3.SDL_strupr(str::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_strlwr(str)
    @ccall libsdl3.SDL_strlwr(str::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_strchr(str, c)
    @ccall libsdl3.SDL_strchr(str::Ptr{Cchar}, c::Cint)::Ptr{Cchar}
end

function SDL_strrchr(str, c)
    @ccall libsdl3.SDL_strrchr(str::Ptr{Cchar}, c::Cint)::Ptr{Cchar}
end

function SDL_strstr(haystack, needle)
    @ccall libsdl3.SDL_strstr(haystack::Ptr{Cchar}, needle::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_strnstr(haystack, needle, maxlen)
    @ccall libsdl3.SDL_strnstr(haystack::Ptr{Cchar}, needle::Ptr{Cchar}, maxlen::Csize_t)::Ptr{Cchar}
end

function SDL_strcasestr(haystack, needle)
    @ccall libsdl3.SDL_strcasestr(haystack::Ptr{Cchar}, needle::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_strtok_r(str, delim, saveptr)
    @ccall libsdl3.SDL_strtok_r(str::Ptr{Cchar}, delim::Ptr{Cchar}, saveptr::Ptr{Ptr{Cchar}})::Ptr{Cchar}
end

function SDL_utf8strlen(str)
    @ccall libsdl3.SDL_utf8strlen(str::Ptr{Cchar})::Csize_t
end

function SDL_utf8strnlen(str, bytes)
    @ccall libsdl3.SDL_utf8strnlen(str::Ptr{Cchar}, bytes::Csize_t)::Csize_t
end

function SDL_itoa(value, str, radix)
    @ccall libsdl3.SDL_itoa(value::Cint, str::Ptr{Cchar}, radix::Cint)::Ptr{Cchar}
end

function SDL_uitoa(value, str, radix)
    @ccall libsdl3.SDL_uitoa(value::Cuint, str::Ptr{Cchar}, radix::Cint)::Ptr{Cchar}
end

function SDL_ltoa(value, str, radix)
    @ccall libsdl3.SDL_ltoa(value::Clong, str::Ptr{Cchar}, radix::Cint)::Ptr{Cchar}
end

function SDL_ultoa(value, str, radix)
    @ccall libsdl3.SDL_ultoa(value::Culong, str::Ptr{Cchar}, radix::Cint)::Ptr{Cchar}
end

function SDL_lltoa(value, str, radix)
    @ccall libsdl3.SDL_lltoa(value::Clonglong, str::Ptr{Cchar}, radix::Cint)::Ptr{Cchar}
end

function SDL_ulltoa(value, str, radix)
    @ccall libsdl3.SDL_ulltoa(value::Culonglong, str::Ptr{Cchar}, radix::Cint)::Ptr{Cchar}
end

function SDL_atoi(str)
    @ccall libsdl3.SDL_atoi(str::Ptr{Cchar})::Cint
end

function SDL_atof(str)
    @ccall libsdl3.SDL_atof(str::Ptr{Cchar})::Cdouble
end

function SDL_strtol(str, endp, base)
    @ccall libsdl3.SDL_strtol(str::Ptr{Cchar}, endp::Ptr{Ptr{Cchar}}, base::Cint)::Clong
end

function SDL_strtoul(str, endp, base)
    @ccall libsdl3.SDL_strtoul(str::Ptr{Cchar}, endp::Ptr{Ptr{Cchar}}, base::Cint)::Culong
end

function SDL_strtoll(str, endp, base)
    @ccall libsdl3.SDL_strtoll(str::Ptr{Cchar}, endp::Ptr{Ptr{Cchar}}, base::Cint)::Clonglong
end

function SDL_strtoull(str, endp, base)
    @ccall libsdl3.SDL_strtoull(str::Ptr{Cchar}, endp::Ptr{Ptr{Cchar}}, base::Cint)::Culonglong
end

function SDL_strtod(str, endp)
    @ccall libsdl3.SDL_strtod(str::Ptr{Cchar}, endp::Ptr{Ptr{Cchar}})::Cdouble
end

function SDL_strcmp(str1, str2)
    @ccall libsdl3.SDL_strcmp(str1::Ptr{Cchar}, str2::Ptr{Cchar})::Cint
end

function SDL_strncmp(str1, str2, maxlen)
    @ccall libsdl3.SDL_strncmp(str1::Ptr{Cchar}, str2::Ptr{Cchar}, maxlen::Csize_t)::Cint
end

function SDL_strcasecmp(str1, str2)
    @ccall libsdl3.SDL_strcasecmp(str1::Ptr{Cchar}, str2::Ptr{Cchar})::Cint
end

function SDL_strncasecmp(str1, str2, maxlen)
    @ccall libsdl3.SDL_strncasecmp(str1::Ptr{Cchar}, str2::Ptr{Cchar}, maxlen::Csize_t)::Cint
end

function SDL_strpbrk(str, breakset)
    @ccall libsdl3.SDL_strpbrk(str::Ptr{Cchar}, breakset::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_StepUTF8(pstr, pslen)
    @ccall libsdl3.SDL_StepUTF8(pstr::Ptr{Ptr{Cchar}}, pslen::Ptr{Csize_t})::Uint32
end

function SDL_StepBackUTF8(start, pstr)
    @ccall libsdl3.SDL_StepBackUTF8(start::Ptr{Cchar}, pstr::Ptr{Ptr{Cchar}})::Uint32
end

function SDL_UCS4ToUTF8(codepoint, dst)
    @ccall libsdl3.SDL_UCS4ToUTF8(codepoint::Uint32, dst::Ptr{Cchar})::Ptr{Cchar}
end

function SDL_srand(seed)
    @ccall libsdl3.SDL_srand(seed::Uint64)::Cvoid
end

function SDL_rand(n)
    @ccall libsdl3.SDL_rand(n::Sint32)::Sint32
end

function SDL_randf()
    @ccall libsdl3.SDL_randf()::Cfloat
end

function SDL_rand_bits()
    @ccall libsdl3.SDL_rand_bits()::Uint32
end

function SDL_rand_r(state, n)
    @ccall libsdl3.SDL_rand_r(state::Ptr{Uint64}, n::Sint32)::Sint32
end

function SDL_randf_r(state)
    @ccall libsdl3.SDL_randf_r(state::Ptr{Uint64})::Cfloat
end

function SDL_rand_bits_r(state)
    @ccall libsdl3.SDL_rand_bits_r(state::Ptr{Uint64})::Uint32
end

function SDL_acos(x)
    @ccall libsdl3.SDL_acos(x::Cdouble)::Cdouble
end

function SDL_acosf(x)
    @ccall libsdl3.SDL_acosf(x::Cfloat)::Cfloat
end

function SDL_asin(x)
    @ccall libsdl3.SDL_asin(x::Cdouble)::Cdouble
end

function SDL_asinf(x)
    @ccall libsdl3.SDL_asinf(x::Cfloat)::Cfloat
end

function SDL_atan(x)
    @ccall libsdl3.SDL_atan(x::Cdouble)::Cdouble
end

function SDL_atanf(x)
    @ccall libsdl3.SDL_atanf(x::Cfloat)::Cfloat
end

function SDL_atan2(y, x)
    @ccall libsdl3.SDL_atan2(y::Cdouble, x::Cdouble)::Cdouble
end

function SDL_atan2f(y, x)
    @ccall libsdl3.SDL_atan2f(y::Cfloat, x::Cfloat)::Cfloat
end

function SDL_ceil(x)
    @ccall libsdl3.SDL_ceil(x::Cdouble)::Cdouble
end

function SDL_ceilf(x)
    @ccall libsdl3.SDL_ceilf(x::Cfloat)::Cfloat
end

function SDL_copysign(x, y)
    @ccall libsdl3.SDL_copysign(x::Cdouble, y::Cdouble)::Cdouble
end

function SDL_copysignf(x, y)
    @ccall libsdl3.SDL_copysignf(x::Cfloat, y::Cfloat)::Cfloat
end

function SDL_cos(x)
    @ccall libsdl3.SDL_cos(x::Cdouble)::Cdouble
end

function SDL_cosf(x)
    @ccall libsdl3.SDL_cosf(x::Cfloat)::Cfloat
end

function SDL_exp(x)
    @ccall libsdl3.SDL_exp(x::Cdouble)::Cdouble
end

function SDL_expf(x)
    @ccall libsdl3.SDL_expf(x::Cfloat)::Cfloat
end

function SDL_fabs(x)
    @ccall libsdl3.SDL_fabs(x::Cdouble)::Cdouble
end

function SDL_fabsf(x)
    @ccall libsdl3.SDL_fabsf(x::Cfloat)::Cfloat
end

function SDL_floor(x)
    @ccall libsdl3.SDL_floor(x::Cdouble)::Cdouble
end

function SDL_floorf(x)
    @ccall libsdl3.SDL_floorf(x::Cfloat)::Cfloat
end

function SDL_trunc(x)
    @ccall libsdl3.SDL_trunc(x::Cdouble)::Cdouble
end

function SDL_truncf(x)
    @ccall libsdl3.SDL_truncf(x::Cfloat)::Cfloat
end

function SDL_fmod(x, y)
    @ccall libsdl3.SDL_fmod(x::Cdouble, y::Cdouble)::Cdouble
end

function SDL_fmodf(x, y)
    @ccall libsdl3.SDL_fmodf(x::Cfloat, y::Cfloat)::Cfloat
end

function SDL_isinf(x)
    @ccall libsdl3.SDL_isinf(x::Cdouble)::Cint
end

function SDL_isinff(x)
    @ccall libsdl3.SDL_isinff(x::Cfloat)::Cint
end

function SDL_isnan(x)
    @ccall libsdl3.SDL_isnan(x::Cdouble)::Cint
end

function SDL_isnanf(x)
    @ccall libsdl3.SDL_isnanf(x::Cfloat)::Cint
end

function SDL_log(x)
    @ccall libsdl3.SDL_log(x::Cdouble)::Cdouble
end

function SDL_logf(x)
    @ccall libsdl3.SDL_logf(x::Cfloat)::Cfloat
end

function SDL_log10(x)
    @ccall libsdl3.SDL_log10(x::Cdouble)::Cdouble
end

function SDL_log10f(x)
    @ccall libsdl3.SDL_log10f(x::Cfloat)::Cfloat
end

function SDL_modf(x, y)
    @ccall libsdl3.SDL_modf(x::Cdouble, y::Ptr{Cdouble})::Cdouble
end

function SDL_modff(x, y)
    @ccall libsdl3.SDL_modff(x::Cfloat, y::Ptr{Cfloat})::Cfloat
end

function SDL_pow(x, y)
    @ccall libsdl3.SDL_pow(x::Cdouble, y::Cdouble)::Cdouble
end

function SDL_powf(x, y)
    @ccall libsdl3.SDL_powf(x::Cfloat, y::Cfloat)::Cfloat
end

function SDL_round(x)
    @ccall libsdl3.SDL_round(x::Cdouble)::Cdouble
end

function SDL_roundf(x)
    @ccall libsdl3.SDL_roundf(x::Cfloat)::Cfloat
end

function SDL_lround(x)
    @ccall libsdl3.SDL_lround(x::Cdouble)::Clong
end

function SDL_lroundf(x)
    @ccall libsdl3.SDL_lroundf(x::Cfloat)::Clong
end

function SDL_scalbn(x, n)
    @ccall libsdl3.SDL_scalbn(x::Cdouble, n::Cint)::Cdouble
end

function SDL_scalbnf(x, n)
    @ccall libsdl3.SDL_scalbnf(x::Cfloat, n::Cint)::Cfloat
end

function SDL_sin(x)
    @ccall libsdl3.SDL_sin(x::Cdouble)::Cdouble
end

function SDL_sinf(x)
    @ccall libsdl3.SDL_sinf(x::Cfloat)::Cfloat
end

function SDL_sqrt(x)
    @ccall libsdl3.SDL_sqrt(x::Cdouble)::Cdouble
end

function SDL_sqrtf(x)
    @ccall libsdl3.SDL_sqrtf(x::Cfloat)::Cfloat
end

function SDL_tan(x)
    @ccall libsdl3.SDL_tan(x::Cdouble)::Cdouble
end

function SDL_tanf(x)
    @ccall libsdl3.SDL_tanf(x::Cfloat)::Cfloat
end

mutable struct SDL_iconv_data_t end

const SDL_iconv_t = Ptr{SDL_iconv_data_t}

function SDL_iconv_open(tocode, fromcode)
    @ccall libsdl3.SDL_iconv_open(tocode::Ptr{Cchar}, fromcode::Ptr{Cchar})::SDL_iconv_t
end

function SDL_iconv_close(cd)
    @ccall libsdl3.SDL_iconv_close(cd::SDL_iconv_t)::Cint
end

function SDL_iconv(cd, inbuf, inbytesleft, outbuf, outbytesleft)
    @ccall libsdl3.SDL_iconv(cd::SDL_iconv_t, inbuf::Ptr{Ptr{Cchar}}, inbytesleft::Ptr{Csize_t}, outbuf::Ptr{Ptr{Cchar}}, outbytesleft::Ptr{Csize_t})::Csize_t
end

struct SDL_StorageInterface
    version::Uint32
    close::Ptr{Cvoid}
    ready::Ptr{Cvoid}
    enumerate::Ptr{Cvoid}
    info::Ptr{Cvoid}
    read_file::Ptr{Cvoid}
    write_file::Ptr{Cvoid}
    mkdir::Ptr{Cvoid}
    remove::Ptr{Cvoid}
    rename::Ptr{Cvoid}
    copy::Ptr{Cvoid}
    space_remaining::Ptr{Cvoid}
end

mutable struct SDL_Storage end

function SDL_OpenTitleStorage(override, props)
    @ccall libsdl3.SDL_OpenTitleStorage(override::Ptr{Cchar}, props::SDL_PropertiesID)::Ptr{SDL_Storage}
end

function SDL_OpenUserStorage(org, app, props)
    @ccall libsdl3.SDL_OpenUserStorage(org::Ptr{Cchar}, app::Ptr{Cchar}, props::SDL_PropertiesID)::Ptr{SDL_Storage}
end

function SDL_OpenFileStorage(path)
    @ccall libsdl3.SDL_OpenFileStorage(path::Ptr{Cchar})::Ptr{SDL_Storage}
end

function SDL_OpenStorage(iface, userdata)
    @ccall libsdl3.SDL_OpenStorage(iface::Ptr{SDL_StorageInterface}, userdata::Ptr{Cvoid})::Ptr{SDL_Storage}
end

function SDL_CloseStorage(storage)
    @ccall libsdl3.SDL_CloseStorage(storage::Ptr{SDL_Storage})::Bool
end

function SDL_StorageReady(storage)
    @ccall libsdl3.SDL_StorageReady(storage::Ptr{SDL_Storage})::Bool
end

function SDL_GetStorageFileSize(storage, path, length)
    @ccall libsdl3.SDL_GetStorageFileSize(storage::Ptr{SDL_Storage}, path::Ptr{Cchar}, length::Ptr{Uint64})::Bool
end

function SDL_ReadStorageFile(storage, path, destination, length)
    @ccall libsdl3.SDL_ReadStorageFile(storage::Ptr{SDL_Storage}, path::Ptr{Cchar}, destination::Ptr{Cvoid}, length::Uint64)::Bool
end

function SDL_WriteStorageFile(storage, path, source, length)
    @ccall libsdl3.SDL_WriteStorageFile(storage::Ptr{SDL_Storage}, path::Ptr{Cchar}, source::Ptr{Cvoid}, length::Uint64)::Bool
end

function SDL_CreateStorageDirectory(storage, path)
    @ccall libsdl3.SDL_CreateStorageDirectory(storage::Ptr{SDL_Storage}, path::Ptr{Cchar})::Bool
end

function SDL_EnumerateStorageDirectory(storage, path, callback, userdata)
    @ccall libsdl3.SDL_EnumerateStorageDirectory(storage::Ptr{SDL_Storage}, path::Ptr{Cchar}, callback::SDL_EnumerateDirectoryCallback, userdata::Ptr{Cvoid})::Bool
end

function SDL_RemoveStoragePath(storage, path)
    @ccall libsdl3.SDL_RemoveStoragePath(storage::Ptr{SDL_Storage}, path::Ptr{Cchar})::Bool
end

function SDL_RenameStoragePath(storage, oldpath, newpath)
    @ccall libsdl3.SDL_RenameStoragePath(storage::Ptr{SDL_Storage}, oldpath::Ptr{Cchar}, newpath::Ptr{Cchar})::Bool
end

function SDL_CopyStorageFile(storage, oldpath, newpath)
    @ccall libsdl3.SDL_CopyStorageFile(storage::Ptr{SDL_Storage}, oldpath::Ptr{Cchar}, newpath::Ptr{Cchar})::Bool
end

function SDL_GetStoragePathInfo(storage, path, info)
    @ccall libsdl3.SDL_GetStoragePathInfo(storage::Ptr{SDL_Storage}, path::Ptr{Cchar}, info::Ptr{SDL_PathInfo})::Bool
end

function SDL_GetStorageSpaceRemaining(storage)
    @ccall libsdl3.SDL_GetStorageSpaceRemaining(storage::Ptr{SDL_Storage})::Uint64
end

function SDL_GlobStorageDirectory(storage, path, pattern, flags, count)
    @ccall libsdl3.SDL_GlobStorageDirectory(storage::Ptr{SDL_Storage}, path::Ptr{Cchar}, pattern::Ptr{Cchar}, flags::SDL_GlobFlags, count::Ptr{Cint})::Ptr{Ptr{Cchar}}
end

function SDL_CreateSurface(width, height, format)
    @ccall libsdl3.SDL_CreateSurface(width::Cint, height::Cint, format::SDL_PixelFormat)::Ptr{SDL_Surface}
end

function SDL_CreateSurfaceFrom(width, height, format, pixels, pitch)
    @ccall libsdl3.SDL_CreateSurfaceFrom(width::Cint, height::Cint, format::SDL_PixelFormat, pixels::Ptr{Cvoid}, pitch::Cint)::Ptr{SDL_Surface}
end

function SDL_DestroySurface(surface)
    @ccall libsdl3.SDL_DestroySurface(surface::Ptr{SDL_Surface})::Cvoid
end

function SDL_GetSurfaceProperties(surface)
    @ccall libsdl3.SDL_GetSurfaceProperties(surface::Ptr{SDL_Surface})::SDL_PropertiesID
end

function SDL_SetSurfaceColorspace(surface, colorspace)
    @ccall libsdl3.SDL_SetSurfaceColorspace(surface::Ptr{SDL_Surface}, colorspace::SDL_Colorspace)::Bool
end

function SDL_GetSurfaceColorspace(surface)
    @ccall libsdl3.SDL_GetSurfaceColorspace(surface::Ptr{SDL_Surface})::SDL_Colorspace
end

function SDL_CreateSurfacePalette(surface)
    @ccall libsdl3.SDL_CreateSurfacePalette(surface::Ptr{SDL_Surface})::Ptr{SDL_Palette}
end

function SDL_SetSurfacePalette(surface, palette)
    @ccall libsdl3.SDL_SetSurfacePalette(surface::Ptr{SDL_Surface}, palette::Ptr{SDL_Palette})::Bool
end

function SDL_GetSurfacePalette(surface)
    @ccall libsdl3.SDL_GetSurfacePalette(surface::Ptr{SDL_Surface})::Ptr{SDL_Palette}
end

function SDL_AddSurfaceAlternateImage(surface, image)
    @ccall libsdl3.SDL_AddSurfaceAlternateImage(surface::Ptr{SDL_Surface}, image::Ptr{SDL_Surface})::Bool
end

function SDL_SurfaceHasAlternateImages(surface)
    @ccall libsdl3.SDL_SurfaceHasAlternateImages(surface::Ptr{SDL_Surface})::Bool
end

function SDL_GetSurfaceImages(surface, count)
    @ccall libsdl3.SDL_GetSurfaceImages(surface::Ptr{SDL_Surface}, count::Ptr{Cint})::Ptr{Ptr{SDL_Surface}}
end

function SDL_RemoveSurfaceAlternateImages(surface)
    @ccall libsdl3.SDL_RemoveSurfaceAlternateImages(surface::Ptr{SDL_Surface})::Cvoid
end

function SDL_LockSurface(surface)
    @ccall libsdl3.SDL_LockSurface(surface::Ptr{SDL_Surface})::Bool
end

function SDL_UnlockSurface(surface)
    @ccall libsdl3.SDL_UnlockSurface(surface::Ptr{SDL_Surface})::Cvoid
end

function SDL_LoadSurface_IO(src, closeio)
    @ccall libsdl3.SDL_LoadSurface_IO(src::Ptr{SDL_IOStream}, closeio::Bool)::Ptr{SDL_Surface}
end

function SDL_LoadSurface(file)
    @ccall libsdl3.SDL_LoadSurface(file::Ptr{Cchar})::Ptr{SDL_Surface}
end

function SDL_LoadBMP_IO(src, closeio)
    @ccall libsdl3.SDL_LoadBMP_IO(src::Ptr{SDL_IOStream}, closeio::Bool)::Ptr{SDL_Surface}
end

function SDL_LoadBMP(file)
    @ccall libsdl3.SDL_LoadBMP(file::Ptr{Cchar})::Ptr{SDL_Surface}
end

function SDL_SaveBMP_IO(surface, dst, closeio)
    @ccall libsdl3.SDL_SaveBMP_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function SDL_SaveBMP(surface, file)
    @ccall libsdl3.SDL_SaveBMP(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function SDL_LoadPNG_IO(src, closeio)
    @ccall libsdl3.SDL_LoadPNG_IO(src::Ptr{SDL_IOStream}, closeio::Bool)::Ptr{SDL_Surface}
end

function SDL_LoadPNG(file)
    @ccall libsdl3.SDL_LoadPNG(file::Ptr{Cchar})::Ptr{SDL_Surface}
end

function SDL_SavePNG_IO(surface, dst, closeio)
    @ccall libsdl3.SDL_SavePNG_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function SDL_SavePNG(surface, file)
    @ccall libsdl3.SDL_SavePNG(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function SDL_SetSurfaceRLE(surface, enabled)
    @ccall libsdl3.SDL_SetSurfaceRLE(surface::Ptr{SDL_Surface}, enabled::Bool)::Bool
end

function SDL_SurfaceHasRLE(surface)
    @ccall libsdl3.SDL_SurfaceHasRLE(surface::Ptr{SDL_Surface})::Bool
end

function SDL_SetSurfaceColorKey(surface, enabled, key)
    @ccall libsdl3.SDL_SetSurfaceColorKey(surface::Ptr{SDL_Surface}, enabled::Bool, key::Uint32)::Bool
end

function SDL_SurfaceHasColorKey(surface)
    @ccall libsdl3.SDL_SurfaceHasColorKey(surface::Ptr{SDL_Surface})::Bool
end

function SDL_GetSurfaceColorKey(surface, key)
    @ccall libsdl3.SDL_GetSurfaceColorKey(surface::Ptr{SDL_Surface}, key::Ptr{Uint32})::Bool
end

function SDL_SetSurfaceColorMod(surface, r, g, b)
    @ccall libsdl3.SDL_SetSurfaceColorMod(surface::Ptr{SDL_Surface}, r::Uint8, g::Uint8, b::Uint8)::Bool
end

function SDL_GetSurfaceColorMod(surface, r, g, b)
    @ccall libsdl3.SDL_GetSurfaceColorMod(surface::Ptr{SDL_Surface}, r::Ptr{Uint8}, g::Ptr{Uint8}, b::Ptr{Uint8})::Bool
end

function SDL_SetSurfaceAlphaMod(surface, alpha)
    @ccall libsdl3.SDL_SetSurfaceAlphaMod(surface::Ptr{SDL_Surface}, alpha::Uint8)::Bool
end

function SDL_GetSurfaceAlphaMod(surface, alpha)
    @ccall libsdl3.SDL_GetSurfaceAlphaMod(surface::Ptr{SDL_Surface}, alpha::Ptr{Uint8})::Bool
end

function SDL_SetSurfaceBlendMode(surface, blendMode)
    @ccall libsdl3.SDL_SetSurfaceBlendMode(surface::Ptr{SDL_Surface}, blendMode::SDL_BlendMode)::Bool
end

function SDL_GetSurfaceBlendMode(surface, blendMode)
    @ccall libsdl3.SDL_GetSurfaceBlendMode(surface::Ptr{SDL_Surface}, blendMode::Ptr{SDL_BlendMode})::Bool
end

function SDL_SetSurfaceClipRect(surface, rect)
    @ccall libsdl3.SDL_SetSurfaceClipRect(surface::Ptr{SDL_Surface}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_GetSurfaceClipRect(surface, rect)
    @ccall libsdl3.SDL_GetSurfaceClipRect(surface::Ptr{SDL_Surface}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_FlipSurface(surface, flip)
    @ccall libsdl3.SDL_FlipSurface(surface::Ptr{SDL_Surface}, flip::SDL_FlipMode)::Bool
end

function SDL_RotateSurface(surface, angle)
    @ccall libsdl3.SDL_RotateSurface(surface::Ptr{SDL_Surface}, angle::Cfloat)::Ptr{SDL_Surface}
end

function SDL_DuplicateSurface(surface)
    @ccall libsdl3.SDL_DuplicateSurface(surface::Ptr{SDL_Surface})::Ptr{SDL_Surface}
end

function SDL_ScaleSurface(surface, width, height, scaleMode)
    @ccall libsdl3.SDL_ScaleSurface(surface::Ptr{SDL_Surface}, width::Cint, height::Cint, scaleMode::SDL_ScaleMode)::Ptr{SDL_Surface}
end

function SDL_ConvertSurface(surface, format)
    @ccall libsdl3.SDL_ConvertSurface(surface::Ptr{SDL_Surface}, format::SDL_PixelFormat)::Ptr{SDL_Surface}
end

function SDL_ConvertSurfaceAndColorspace(surface, format, palette, colorspace, props)
    @ccall libsdl3.SDL_ConvertSurfaceAndColorspace(surface::Ptr{SDL_Surface}, format::SDL_PixelFormat, palette::Ptr{SDL_Palette}, colorspace::SDL_Colorspace, props::SDL_PropertiesID)::Ptr{SDL_Surface}
end

function SDL_ConvertPixels(width, height, src_format, src, src_pitch, dst_format, dst, dst_pitch)
    @ccall libsdl3.SDL_ConvertPixels(width::Cint, height::Cint, src_format::SDL_PixelFormat, src::Ptr{Cvoid}, src_pitch::Cint, dst_format::SDL_PixelFormat, dst::Ptr{Cvoid}, dst_pitch::Cint)::Bool
end

function SDL_ConvertPixelsAndColorspace(width, height, src_format, src_colorspace, src_properties, src, src_pitch, dst_format, dst_colorspace, dst_properties, dst, dst_pitch)
    @ccall libsdl3.SDL_ConvertPixelsAndColorspace(width::Cint, height::Cint, src_format::SDL_PixelFormat, src_colorspace::SDL_Colorspace, src_properties::SDL_PropertiesID, src::Ptr{Cvoid}, src_pitch::Cint, dst_format::SDL_PixelFormat, dst_colorspace::SDL_Colorspace, dst_properties::SDL_PropertiesID, dst::Ptr{Cvoid}, dst_pitch::Cint)::Bool
end

function SDL_PremultiplyAlpha(width, height, src_format, src, src_pitch, dst_format, dst, dst_pitch, linear)
    @ccall libsdl3.SDL_PremultiplyAlpha(width::Cint, height::Cint, src_format::SDL_PixelFormat, src::Ptr{Cvoid}, src_pitch::Cint, dst_format::SDL_PixelFormat, dst::Ptr{Cvoid}, dst_pitch::Cint, linear::Bool)::Bool
end

function SDL_PremultiplySurfaceAlpha(surface, linear)
    @ccall libsdl3.SDL_PremultiplySurfaceAlpha(surface::Ptr{SDL_Surface}, linear::Bool)::Bool
end

function SDL_ClearSurface(surface, r, g, b, a)
    @ccall libsdl3.SDL_ClearSurface(surface::Ptr{SDL_Surface}, r::Cfloat, g::Cfloat, b::Cfloat, a::Cfloat)::Bool
end

function SDL_FillSurfaceRect(dst, rect, color)
    @ccall libsdl3.SDL_FillSurfaceRect(dst::Ptr{SDL_Surface}, rect::Ptr{SDL_Rect}, color::Uint32)::Bool
end

function SDL_FillSurfaceRects(dst, rects, count, color)
    @ccall libsdl3.SDL_FillSurfaceRects(dst::Ptr{SDL_Surface}, rects::Ptr{SDL_Rect}, count::Cint, color::Uint32)::Bool
end

function SDL_BlitSurface(src, srcrect, dst, dstrect)
    @ccall libsdl3.SDL_BlitSurface(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect})::Bool
end

function SDL_BlitSurfaceUnchecked(src, srcrect, dst, dstrect)
    @ccall libsdl3.SDL_BlitSurfaceUnchecked(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect})::Bool
end

function SDL_BlitSurfaceScaled(src, srcrect, dst, dstrect, scaleMode)
    @ccall libsdl3.SDL_BlitSurfaceScaled(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect}, scaleMode::SDL_ScaleMode)::Bool
end

function SDL_BlitSurfaceUncheckedScaled(src, srcrect, dst, dstrect, scaleMode)
    @ccall libsdl3.SDL_BlitSurfaceUncheckedScaled(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect}, scaleMode::SDL_ScaleMode)::Bool
end

function SDL_StretchSurface(src, srcrect, dst, dstrect, scaleMode)
    @ccall libsdl3.SDL_StretchSurface(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect}, scaleMode::SDL_ScaleMode)::Bool
end

function SDL_BlitSurfaceTiled(src, srcrect, dst, dstrect)
    @ccall libsdl3.SDL_BlitSurfaceTiled(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect})::Bool
end

function SDL_BlitSurfaceTiledWithScale(src, srcrect, scale, scaleMode, dst, dstrect)
    @ccall libsdl3.SDL_BlitSurfaceTiledWithScale(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, scale::Cfloat, scaleMode::SDL_ScaleMode, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect})::Bool
end

function SDL_BlitSurface9Grid(src, srcrect, left_width, right_width, top_height, bottom_height, scale, scaleMode, dst, dstrect)
    @ccall libsdl3.SDL_BlitSurface9Grid(src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, left_width::Cint, right_width::Cint, top_height::Cint, bottom_height::Cint, scale::Cfloat, scaleMode::SDL_ScaleMode, dst::Ptr{SDL_Surface}, dstrect::Ptr{SDL_Rect})::Bool
end

function SDL_MapSurfaceRGB(surface, r, g, b)
    @ccall libsdl3.SDL_MapSurfaceRGB(surface::Ptr{SDL_Surface}, r::Uint8, g::Uint8, b::Uint8)::Uint32
end

function SDL_MapSurfaceRGBA(surface, r, g, b, a)
    @ccall libsdl3.SDL_MapSurfaceRGBA(surface::Ptr{SDL_Surface}, r::Uint8, g::Uint8, b::Uint8, a::Uint8)::Uint32
end

function SDL_ReadSurfacePixel(surface, x, y, r, g, b, a)
    @ccall libsdl3.SDL_ReadSurfacePixel(surface::Ptr{SDL_Surface}, x::Cint, y::Cint, r::Ptr{Uint8}, g::Ptr{Uint8}, b::Ptr{Uint8}, a::Ptr{Uint8})::Bool
end

function SDL_ReadSurfacePixelFloat(surface, x, y, r, g, b, a)
    @ccall libsdl3.SDL_ReadSurfacePixelFloat(surface::Ptr{SDL_Surface}, x::Cint, y::Cint, r::Ptr{Cfloat}, g::Ptr{Cfloat}, b::Ptr{Cfloat}, a::Ptr{Cfloat})::Bool
end

function SDL_WriteSurfacePixel(surface, x, y, r, g, b, a)
    @ccall libsdl3.SDL_WriteSurfacePixel(surface::Ptr{SDL_Surface}, x::Cint, y::Cint, r::Uint8, g::Uint8, b::Uint8, a::Uint8)::Bool
end

function SDL_WriteSurfacePixelFloat(surface, x, y, r, g, b, a)
    @ccall libsdl3.SDL_WriteSurfacePixelFloat(surface::Ptr{SDL_Surface}, x::Cint, y::Cint, r::Cfloat, g::Cfloat, b::Cfloat, a::Cfloat)::Bool
end

mutable struct _XEvent end

const XEvent = _XEvent

# typedef bool ( SDLCALL * SDL_X11EventHook ) ( void * userdata , XEvent * xevent )
const SDL_X11EventHook = Ptr{Cvoid}

function SDL_SetX11EventHook(callback, userdata)
    @ccall libsdl3.SDL_SetX11EventHook(callback::SDL_X11EventHook, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_SetLinuxThreadPriority(threadID, priority)
    @ccall libsdl3.SDL_SetLinuxThreadPriority(threadID::Sint64, priority::Cint)::Bool
end

function SDL_SetLinuxThreadPriorityAndPolicy(threadID, sdlPriority, schedPolicy)
    @ccall libsdl3.SDL_SetLinuxThreadPriorityAndPolicy(threadID::Sint64, sdlPriority::Cint, schedPolicy::Cint)::Bool
end

function SDL_IsTablet()
    @ccall libsdl3.SDL_IsTablet()::Bool
end

function SDL_IsTV()
    @ccall libsdl3.SDL_IsTV()::Bool
end

const SDL_Sandbox = UInt32
const SDL_SANDBOX_NONE = 0 % UInt32
const SDL_SANDBOX_UNKNOWN_CONTAINER = 1 % UInt32
const SDL_SANDBOX_FLATPAK = 2 % UInt32
const SDL_SANDBOX_SNAP = 3 % UInt32
const SDL_SANDBOX_MACOS = 4 % UInt32

function SDL_GetSandbox()
    @ccall libsdl3.SDL_GetSandbox()::SDL_Sandbox
end

function SDL_OnApplicationWillTerminate()
    @ccall libsdl3.SDL_OnApplicationWillTerminate()::Cvoid
end

function SDL_OnApplicationDidReceiveMemoryWarning()
    @ccall libsdl3.SDL_OnApplicationDidReceiveMemoryWarning()::Cvoid
end

function SDL_OnApplicationWillEnterBackground()
    @ccall libsdl3.SDL_OnApplicationWillEnterBackground()::Cvoid
end

function SDL_OnApplicationDidEnterBackground()
    @ccall libsdl3.SDL_OnApplicationDidEnterBackground()::Cvoid
end

function SDL_OnApplicationWillEnterForeground()
    @ccall libsdl3.SDL_OnApplicationWillEnterForeground()::Cvoid
end

function SDL_OnApplicationDidEnterForeground()
    @ccall libsdl3.SDL_OnApplicationDidEnterForeground()::Cvoid
end

# typedef int ( SDLCALL * SDL_ThreadFunction ) ( void * data )
const SDL_ThreadFunction = Ptr{Cvoid}

mutable struct SDL_Thread end

function SDL_CreateThreadRuntime(fn, name, data, pfnBeginThread, pfnEndThread)
    @ccall libsdl3.SDL_CreateThreadRuntime(fn::SDL_ThreadFunction, name::Ptr{Cchar}, data::Ptr{Cvoid}, pfnBeginThread::SDL_FunctionPointer, pfnEndThread::SDL_FunctionPointer)::Ptr{SDL_Thread}
end

function SDL_CreateThreadWithPropertiesRuntime(props, pfnBeginThread, pfnEndThread)
    @ccall libsdl3.SDL_CreateThreadWithPropertiesRuntime(props::SDL_PropertiesID, pfnBeginThread::SDL_FunctionPointer, pfnEndThread::SDL_FunctionPointer)::Ptr{SDL_Thread}
end

const SDL_TLSID = SDL_AtomicInt

const SDL_ThreadPriority = UInt32
const SDL_THREAD_PRIORITY_LOW = 0 % UInt32
const SDL_THREAD_PRIORITY_NORMAL = 1 % UInt32
const SDL_THREAD_PRIORITY_HIGH = 2 % UInt32
const SDL_THREAD_PRIORITY_TIME_CRITICAL = 3 % UInt32

const SDL_ThreadState = UInt32
const SDL_THREAD_UNKNOWN = 0 % UInt32
const SDL_THREAD_ALIVE = 1 % UInt32
const SDL_THREAD_DETACHED = 2 % UInt32
const SDL_THREAD_COMPLETE = 3 % UInt32

function SDL_GetThreadName(thread)
    @ccall libsdl3.SDL_GetThreadName(thread::Ptr{SDL_Thread})::Ptr{Cchar}
end

function SDL_GetCurrentThreadID()
    @ccall libsdl3.SDL_GetCurrentThreadID()::SDL_ThreadID
end

function SDL_GetThreadID(thread)
    @ccall libsdl3.SDL_GetThreadID(thread::Ptr{SDL_Thread})::SDL_ThreadID
end

function SDL_SetCurrentThreadPriority(priority)
    @ccall libsdl3.SDL_SetCurrentThreadPriority(priority::SDL_ThreadPriority)::Bool
end

function SDL_WaitThread(thread, status)
    @ccall libsdl3.SDL_WaitThread(thread::Ptr{SDL_Thread}, status::Ptr{Cint})::Cvoid
end

function SDL_GetThreadState(thread)
    @ccall libsdl3.SDL_GetThreadState(thread::Ptr{SDL_Thread})::SDL_ThreadState
end

function SDL_DetachThread(thread)
    @ccall libsdl3.SDL_DetachThread(thread::Ptr{SDL_Thread})::Cvoid
end

function SDL_GetTLS(id)
    @ccall libsdl3.SDL_GetTLS(id::Ptr{SDL_TLSID})::Ptr{Cvoid}
end

# typedef void ( SDLCALL * SDL_TLSDestructorCallback ) ( void * value )
const SDL_TLSDestructorCallback = Ptr{Cvoid}

function SDL_SetTLS(id, value, destructor)
    @ccall libsdl3.SDL_SetTLS(id::Ptr{SDL_TLSID}, value::Ptr{Cvoid}, destructor::SDL_TLSDestructorCallback)::Bool
end

function SDL_CleanupTLS()
    @ccall libsdl3.SDL_CleanupTLS()::Cvoid
end

struct SDL_DateTime
    year::Cint
    month::Cint
    day::Cint
    hour::Cint
    minute::Cint
    second::Cint
    nanosecond::Cint
    day_of_week::Cint
    utc_offset::Cint
end

const SDL_DateFormat = UInt32
const SDL_DATE_FORMAT_YYYYMMDD = 0 % UInt32
const SDL_DATE_FORMAT_DDMMYYYY = 1 % UInt32
const SDL_DATE_FORMAT_MMDDYYYY = 2 % UInt32

const SDL_TimeFormat = UInt32
const SDL_TIME_FORMAT_24HR = 0 % UInt32
const SDL_TIME_FORMAT_12HR = 1 % UInt32

function SDL_GetDateTimeLocalePreferences(dateFormat, timeFormat)
    @ccall libsdl3.SDL_GetDateTimeLocalePreferences(dateFormat::Ptr{SDL_DateFormat}, timeFormat::Ptr{SDL_TimeFormat})::Bool
end

function SDL_GetCurrentTime(ticks)
    @ccall libsdl3.SDL_GetCurrentTime(ticks::Ptr{SDL_Time})::Bool
end

function SDL_TimeToDateTime(ticks, dt, localTime)
    @ccall libsdl3.SDL_TimeToDateTime(ticks::SDL_Time, dt::Ptr{SDL_DateTime}, localTime::Bool)::Bool
end

function SDL_DateTimeToTime(dt, ticks)
    @ccall libsdl3.SDL_DateTimeToTime(dt::Ptr{SDL_DateTime}, ticks::Ptr{SDL_Time})::Bool
end

function SDL_TimeToWindows(ticks, dwLowDateTime, dwHighDateTime)
    @ccall libsdl3.SDL_TimeToWindows(ticks::SDL_Time, dwLowDateTime::Ptr{Uint32}, dwHighDateTime::Ptr{Uint32})::Cvoid
end

function SDL_TimeFromWindows(dwLowDateTime, dwHighDateTime)
    @ccall libsdl3.SDL_TimeFromWindows(dwLowDateTime::Uint32, dwHighDateTime::Uint32)::SDL_Time
end

function SDL_GetDaysInMonth(year, month)
    @ccall libsdl3.SDL_GetDaysInMonth(year::Cint, month::Cint)::Cint
end

function SDL_GetDayOfYear(year, month, day)
    @ccall libsdl3.SDL_GetDayOfYear(year::Cint, month::Cint, day::Cint)::Cint
end

function SDL_GetDayOfWeek(year, month, day)
    @ccall libsdl3.SDL_GetDayOfWeek(year::Cint, month::Cint, day::Cint)::Cint
end

function SDL_GetTicks()
    @ccall libsdl3.SDL_GetTicks()::Uint64
end

function SDL_GetTicksNS()
    @ccall libsdl3.SDL_GetTicksNS()::Uint64
end

function SDL_GetPerformanceCounter()
    @ccall libsdl3.SDL_GetPerformanceCounter()::Uint64
end

function SDL_GetPerformanceFrequency()
    @ccall libsdl3.SDL_GetPerformanceFrequency()::Uint64
end

function SDL_Delay(ms)
    @ccall libsdl3.SDL_Delay(ms::Uint32)::Cvoid
end

function SDL_DelayNS(ns)
    @ccall libsdl3.SDL_DelayNS(ns::Uint64)::Cvoid
end

function SDL_DelayPrecise(ns)
    @ccall libsdl3.SDL_DelayPrecise(ns::Uint64)::Cvoid
end

const SDL_TimerID = Uint32

# typedef Uint32 ( SDLCALL * SDL_TimerCallback ) ( void * userdata , SDL_TimerID timerID , Uint32 interval )
const SDL_TimerCallback = Ptr{Cvoid}

function SDL_AddTimer(interval, callback, userdata)
    @ccall libsdl3.SDL_AddTimer(interval::Uint32, callback::SDL_TimerCallback, userdata::Ptr{Cvoid})::SDL_TimerID
end

# typedef Uint64 ( SDLCALL * SDL_NSTimerCallback ) ( void * userdata , SDL_TimerID timerID , Uint64 interval )
const SDL_NSTimerCallback = Ptr{Cvoid}

function SDL_AddTimerNS(interval, callback, userdata)
    @ccall libsdl3.SDL_AddTimerNS(interval::Uint64, callback::SDL_NSTimerCallback, userdata::Ptr{Cvoid})::SDL_TimerID
end

function SDL_RemoveTimer(id)
    @ccall libsdl3.SDL_RemoveTimer(id::SDL_TimerID)::Bool
end

const SDL_TouchDeviceType = Int32
const SDL_TOUCH_DEVICE_INVALID = -1 % Int32
const SDL_TOUCH_DEVICE_DIRECT = 0 % Int32
const SDL_TOUCH_DEVICE_INDIRECT_ABSOLUTE = 1 % Int32
const SDL_TOUCH_DEVICE_INDIRECT_RELATIVE = 2 % Int32

struct SDL_Finger
    id::SDL_FingerID
    x::Cfloat
    y::Cfloat
    pressure::Cfloat
end

function SDL_GetTouchDevices(count)
    @ccall libsdl3.SDL_GetTouchDevices(count::Ptr{Cint})::Ptr{SDL_TouchID}
end

function SDL_GetTouchDeviceName(touchID)
    @ccall libsdl3.SDL_GetTouchDeviceName(touchID::SDL_TouchID)::Ptr{Cchar}
end

function SDL_GetTouchDeviceType(touchID)
    @ccall libsdl3.SDL_GetTouchDeviceType(touchID::SDL_TouchID)::SDL_TouchDeviceType
end

function SDL_GetTouchFingers(touchID, count)
    @ccall libsdl3.SDL_GetTouchFingers(touchID::SDL_TouchID, count::Ptr{Cint})::Ptr{Ptr{SDL_Finger}}
end

mutable struct SDL_Tray end

mutable struct SDL_TrayMenu end

mutable struct SDL_TrayEntry end

const SDL_TrayEntryFlags = Uint32

# typedef void ( SDLCALL * SDL_TrayCallback ) ( void * userdata , SDL_TrayEntry * entry )
const SDL_TrayCallback = Ptr{Cvoid}

function SDL_CreateTray(icon, tooltip)
    @ccall libsdl3.SDL_CreateTray(icon::Ptr{SDL_Surface}, tooltip::Ptr{Cchar})::Ptr{SDL_Tray}
end

function SDL_SetTrayIcon(tray, icon)
    @ccall libsdl3.SDL_SetTrayIcon(tray::Ptr{SDL_Tray}, icon::Ptr{SDL_Surface})::Cvoid
end

function SDL_SetTrayTooltip(tray, tooltip)
    @ccall libsdl3.SDL_SetTrayTooltip(tray::Ptr{SDL_Tray}, tooltip::Ptr{Cchar})::Cvoid
end

function SDL_CreateTrayMenu(tray)
    @ccall libsdl3.SDL_CreateTrayMenu(tray::Ptr{SDL_Tray})::Ptr{SDL_TrayMenu}
end

function SDL_CreateTraySubmenu(entry)
    @ccall libsdl3.SDL_CreateTraySubmenu(entry::Ptr{SDL_TrayEntry})::Ptr{SDL_TrayMenu}
end

function SDL_GetTrayMenu(tray)
    @ccall libsdl3.SDL_GetTrayMenu(tray::Ptr{SDL_Tray})::Ptr{SDL_TrayMenu}
end

function SDL_GetTraySubmenu(entry)
    @ccall libsdl3.SDL_GetTraySubmenu(entry::Ptr{SDL_TrayEntry})::Ptr{SDL_TrayMenu}
end

function SDL_GetTrayEntries(menu, count)
    @ccall libsdl3.SDL_GetTrayEntries(menu::Ptr{SDL_TrayMenu}, count::Ptr{Cint})::Ptr{Ptr{SDL_TrayEntry}}
end

function SDL_RemoveTrayEntry(entry)
    @ccall libsdl3.SDL_RemoveTrayEntry(entry::Ptr{SDL_TrayEntry})::Cvoid
end

function SDL_InsertTrayEntryAt(menu, pos, label, flags)
    @ccall libsdl3.SDL_InsertTrayEntryAt(menu::Ptr{SDL_TrayMenu}, pos::Cint, label::Ptr{Cchar}, flags::SDL_TrayEntryFlags)::Ptr{SDL_TrayEntry}
end

function SDL_SetTrayEntryLabel(entry, label)
    @ccall libsdl3.SDL_SetTrayEntryLabel(entry::Ptr{SDL_TrayEntry}, label::Ptr{Cchar})::Cvoid
end

function SDL_GetTrayEntryLabel(entry)
    @ccall libsdl3.SDL_GetTrayEntryLabel(entry::Ptr{SDL_TrayEntry})::Ptr{Cchar}
end

function SDL_SetTrayEntryChecked(entry, checked)
    @ccall libsdl3.SDL_SetTrayEntryChecked(entry::Ptr{SDL_TrayEntry}, checked::Bool)::Cvoid
end

function SDL_GetTrayEntryChecked(entry)
    @ccall libsdl3.SDL_GetTrayEntryChecked(entry::Ptr{SDL_TrayEntry})::Bool
end

function SDL_SetTrayEntryEnabled(entry, enabled)
    @ccall libsdl3.SDL_SetTrayEntryEnabled(entry::Ptr{SDL_TrayEntry}, enabled::Bool)::Cvoid
end

function SDL_GetTrayEntryEnabled(entry)
    @ccall libsdl3.SDL_GetTrayEntryEnabled(entry::Ptr{SDL_TrayEntry})::Bool
end

function SDL_SetTrayEntryCallback(entry, callback, userdata)
    @ccall libsdl3.SDL_SetTrayEntryCallback(entry::Ptr{SDL_TrayEntry}, callback::SDL_TrayCallback, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_ClickTrayEntry(entry)
    @ccall libsdl3.SDL_ClickTrayEntry(entry::Ptr{SDL_TrayEntry})::Cvoid
end

function SDL_DestroyTray(tray)
    @ccall libsdl3.SDL_DestroyTray(tray::Ptr{SDL_Tray})::Cvoid
end

function SDL_GetTrayEntryParent(entry)
    @ccall libsdl3.SDL_GetTrayEntryParent(entry::Ptr{SDL_TrayEntry})::Ptr{SDL_TrayMenu}
end

function SDL_GetTrayMenuParentEntry(menu)
    @ccall libsdl3.SDL_GetTrayMenuParentEntry(menu::Ptr{SDL_TrayMenu})::Ptr{SDL_TrayEntry}
end

function SDL_GetTrayMenuParentTray(menu)
    @ccall libsdl3.SDL_GetTrayMenuParentTray(menu::Ptr{SDL_TrayMenu})::Ptr{SDL_Tray}
end

function SDL_UpdateTrays()
    @ccall libsdl3.SDL_UpdateTrays()::Cvoid
end

function SDL_GetVersion()
    @ccall libsdl3.SDL_GetVersion()::Cint
end

function SDL_GetRevision()
    @ccall libsdl3.SDL_GetRevision()::Ptr{Cchar}
end

const SDL_SystemTheme = UInt32
const SDL_SYSTEM_THEME_UNKNOWN = 0 % UInt32
const SDL_SYSTEM_THEME_LIGHT = 1 % UInt32
const SDL_SYSTEM_THEME_DARK = 2 % UInt32

mutable struct SDL_DisplayModeData end

struct SDL_DisplayMode
    displayID::SDL_DisplayID
    format::SDL_PixelFormat
    w::Cint
    h::Cint
    pixel_density::Cfloat
    refresh_rate::Cfloat
    refresh_rate_numerator::Cint
    refresh_rate_denominator::Cint
    internal::Ptr{SDL_DisplayModeData}
end

const SDL_DisplayOrientation = UInt32
const SDL_ORIENTATION_UNKNOWN = 0 % UInt32
const SDL_ORIENTATION_LANDSCAPE = 1 % UInt32
const SDL_ORIENTATION_LANDSCAPE_FLIPPED = 2 % UInt32
const SDL_ORIENTATION_PORTRAIT = 3 % UInt32
const SDL_ORIENTATION_PORTRAIT_FLIPPED = 4 % UInt32

const SDL_FlashOperation = UInt32
const SDL_FLASH_CANCEL = 0 % UInt32
const SDL_FLASH_BRIEFLY = 1 % UInt32
const SDL_FLASH_UNTIL_FOCUSED = 2 % UInt32

const SDL_ProgressState = Int32
const SDL_PROGRESS_STATE_INVALID = -1 % Int32
const SDL_PROGRESS_STATE_NONE = 0 % Int32
const SDL_PROGRESS_STATE_INDETERMINATE = 1 % Int32
const SDL_PROGRESS_STATE_NORMAL = 2 % Int32
const SDL_PROGRESS_STATE_PAUSED = 3 % Int32
const SDL_PROGRESS_STATE_ERROR = 4 % Int32

mutable struct SDL_GLContextState end

const SDL_GLContext = Ptr{SDL_GLContextState}

const SDL_EGLDisplay = Ptr{Cvoid}

const SDL_EGLConfig = Ptr{Cvoid}

const SDL_EGLSurface = Ptr{Cvoid}

const SDL_EGLAttrib = Cptrdiff_t

const SDL_EGLint = Cint

# typedef SDL_EGLAttrib * ( SDLCALL * SDL_EGLAttribArrayCallback ) ( void * userdata )
const SDL_EGLAttribArrayCallback = Ptr{Cvoid}

# typedef SDL_EGLint * ( SDLCALL * SDL_EGLIntArrayCallback ) ( void * userdata , SDL_EGLDisplay display , SDL_EGLConfig config )
const SDL_EGLIntArrayCallback = Ptr{Cvoid}

const SDL_GLAttr = UInt32
const SDL_GL_RED_SIZE = 0 % UInt32
const SDL_GL_GREEN_SIZE = 1 % UInt32
const SDL_GL_BLUE_SIZE = 2 % UInt32
const SDL_GL_ALPHA_SIZE = 3 % UInt32
const SDL_GL_BUFFER_SIZE = 4 % UInt32
const SDL_GL_DOUBLEBUFFER = 5 % UInt32
const SDL_GL_DEPTH_SIZE = 6 % UInt32
const SDL_GL_STENCIL_SIZE = 7 % UInt32
const SDL_GL_ACCUM_RED_SIZE = 8 % UInt32
const SDL_GL_ACCUM_GREEN_SIZE = 9 % UInt32
const SDL_GL_ACCUM_BLUE_SIZE = 10 % UInt32
const SDL_GL_ACCUM_ALPHA_SIZE = 11 % UInt32
const SDL_GL_STEREO = 12 % UInt32
const SDL_GL_MULTISAMPLEBUFFERS = 13 % UInt32
const SDL_GL_MULTISAMPLESAMPLES = 14 % UInt32
const SDL_GL_ACCELERATED_VISUAL = 15 % UInt32
const SDL_GL_RETAINED_BACKING = 16 % UInt32
const SDL_GL_CONTEXT_MAJOR_VERSION = 17 % UInt32
const SDL_GL_CONTEXT_MINOR_VERSION = 18 % UInt32
const SDL_GL_CONTEXT_FLAGS = 19 % UInt32
const SDL_GL_CONTEXT_PROFILE_MASK = 20 % UInt32
const SDL_GL_SHARE_WITH_CURRENT_CONTEXT = 21 % UInt32
const SDL_GL_FRAMEBUFFER_SRGB_CAPABLE = 22 % UInt32
const SDL_GL_CONTEXT_RELEASE_BEHAVIOR = 23 % UInt32
const SDL_GL_CONTEXT_RESET_NOTIFICATION = 24 % UInt32
const SDL_GL_CONTEXT_NO_ERROR = 25 % UInt32
const SDL_GL_FLOATBUFFERS = 26 % UInt32
const SDL_GL_EGL_PLATFORM = 27 % UInt32

const SDL_GLProfile = Uint32

const SDL_GLContextFlag = Uint32

const SDL_GLContextReleaseFlag = Uint32

const SDL_GLContextResetNotification = Uint32

function SDL_GetNumVideoDrivers()
    @ccall libsdl3.SDL_GetNumVideoDrivers()::Cint
end

function SDL_GetVideoDriver(index)
    @ccall libsdl3.SDL_GetVideoDriver(index::Cint)::Ptr{Cchar}
end

function SDL_GetCurrentVideoDriver()
    @ccall libsdl3.SDL_GetCurrentVideoDriver()::Ptr{Cchar}
end

function SDL_GetSystemTheme()
    @ccall libsdl3.SDL_GetSystemTheme()::SDL_SystemTheme
end

function SDL_GetDisplays(count)
    @ccall libsdl3.SDL_GetDisplays(count::Ptr{Cint})::Ptr{SDL_DisplayID}
end

function SDL_GetPrimaryDisplay()
    @ccall libsdl3.SDL_GetPrimaryDisplay()::SDL_DisplayID
end

function SDL_GetDisplayProperties(displayID)
    @ccall libsdl3.SDL_GetDisplayProperties(displayID::SDL_DisplayID)::SDL_PropertiesID
end

function SDL_GetDisplayName(displayID)
    @ccall libsdl3.SDL_GetDisplayName(displayID::SDL_DisplayID)::Ptr{Cchar}
end

function SDL_GetDisplayBounds(displayID, rect)
    @ccall libsdl3.SDL_GetDisplayBounds(displayID::SDL_DisplayID, rect::Ptr{SDL_Rect})::Bool
end

function SDL_GetDisplayUsableBounds(displayID, rect)
    @ccall libsdl3.SDL_GetDisplayUsableBounds(displayID::SDL_DisplayID, rect::Ptr{SDL_Rect})::Bool
end

function SDL_GetNaturalDisplayOrientation(displayID)
    @ccall libsdl3.SDL_GetNaturalDisplayOrientation(displayID::SDL_DisplayID)::SDL_DisplayOrientation
end

function SDL_GetCurrentDisplayOrientation(displayID)
    @ccall libsdl3.SDL_GetCurrentDisplayOrientation(displayID::SDL_DisplayID)::SDL_DisplayOrientation
end

function SDL_GetDisplayContentScale(displayID)
    @ccall libsdl3.SDL_GetDisplayContentScale(displayID::SDL_DisplayID)::Cfloat
end

function SDL_GetFullscreenDisplayModes(displayID, count)
    @ccall libsdl3.SDL_GetFullscreenDisplayModes(displayID::SDL_DisplayID, count::Ptr{Cint})::Ptr{Ptr{SDL_DisplayMode}}
end

function SDL_GetClosestFullscreenDisplayMode(displayID, w, h, refresh_rate, include_high_density_modes, closest)
    @ccall libsdl3.SDL_GetClosestFullscreenDisplayMode(displayID::SDL_DisplayID, w::Cint, h::Cint, refresh_rate::Cfloat, include_high_density_modes::Bool, closest::Ptr{SDL_DisplayMode})::Bool
end

function SDL_GetDesktopDisplayMode(displayID)
    @ccall libsdl3.SDL_GetDesktopDisplayMode(displayID::SDL_DisplayID)::Ptr{SDL_DisplayMode}
end

function SDL_GetCurrentDisplayMode(displayID)
    @ccall libsdl3.SDL_GetCurrentDisplayMode(displayID::SDL_DisplayID)::Ptr{SDL_DisplayMode}
end

function SDL_GetDisplayForPoint(point)
    @ccall libsdl3.SDL_GetDisplayForPoint(point::Ptr{SDL_Point})::SDL_DisplayID
end

function SDL_GetDisplayForRect(rect)
    @ccall libsdl3.SDL_GetDisplayForRect(rect::Ptr{SDL_Rect})::SDL_DisplayID
end

function SDL_GetDisplayForWindow(window)
    @ccall libsdl3.SDL_GetDisplayForWindow(window::Ptr{SDL_Window})::SDL_DisplayID
end

function SDL_GetWindowPixelDensity(window)
    @ccall libsdl3.SDL_GetWindowPixelDensity(window::Ptr{SDL_Window})::Cfloat
end

function SDL_GetWindowDisplayScale(window)
    @ccall libsdl3.SDL_GetWindowDisplayScale(window::Ptr{SDL_Window})::Cfloat
end

function SDL_SetWindowFullscreenMode(window, mode)
    @ccall libsdl3.SDL_SetWindowFullscreenMode(window::Ptr{SDL_Window}, mode::Ptr{SDL_DisplayMode})::Bool
end

function SDL_GetWindowFullscreenMode(window)
    @ccall libsdl3.SDL_GetWindowFullscreenMode(window::Ptr{SDL_Window})::Ptr{SDL_DisplayMode}
end

function SDL_GetWindowICCProfile(window, size)
    @ccall libsdl3.SDL_GetWindowICCProfile(window::Ptr{SDL_Window}, size::Ptr{Csize_t})::Ptr{Cvoid}
end

function SDL_GetWindowPixelFormat(window)
    @ccall libsdl3.SDL_GetWindowPixelFormat(window::Ptr{SDL_Window})::SDL_PixelFormat
end

function SDL_GetWindows(count)
    @ccall libsdl3.SDL_GetWindows(count::Ptr{Cint})::Ptr{Ptr{SDL_Window}}
end

function SDL_CreateWindow(title, w, h, flags)
    @ccall libsdl3.SDL_CreateWindow(title::Ptr{Cchar}, w::Cint, h::Cint, flags::SDL_WindowFlags)::Ptr{SDL_Window}
end

function SDL_CreatePopupWindow(parent, offset_x, offset_y, w, h, flags)
    @ccall libsdl3.SDL_CreatePopupWindow(parent::Ptr{SDL_Window}, offset_x::Cint, offset_y::Cint, w::Cint, h::Cint, flags::SDL_WindowFlags)::Ptr{SDL_Window}
end

function SDL_CreateWindowWithProperties(props)
    @ccall libsdl3.SDL_CreateWindowWithProperties(props::SDL_PropertiesID)::Ptr{SDL_Window}
end

function SDL_GetWindowID(window)
    @ccall libsdl3.SDL_GetWindowID(window::Ptr{SDL_Window})::SDL_WindowID
end

function SDL_GetWindowFromID(id)
    @ccall libsdl3.SDL_GetWindowFromID(id::SDL_WindowID)::Ptr{SDL_Window}
end

function SDL_GetWindowParent(window)
    @ccall libsdl3.SDL_GetWindowParent(window::Ptr{SDL_Window})::Ptr{SDL_Window}
end

function SDL_GetWindowProperties(window)
    @ccall libsdl3.SDL_GetWindowProperties(window::Ptr{SDL_Window})::SDL_PropertiesID
end

function SDL_GetWindowFlags(window)
    @ccall libsdl3.SDL_GetWindowFlags(window::Ptr{SDL_Window})::SDL_WindowFlags
end

function SDL_SetWindowTitle(window, title)
    @ccall libsdl3.SDL_SetWindowTitle(window::Ptr{SDL_Window}, title::Ptr{Cchar})::Bool
end

function SDL_GetWindowTitle(window)
    @ccall libsdl3.SDL_GetWindowTitle(window::Ptr{SDL_Window})::Ptr{Cchar}
end

function SDL_SetWindowIcon(window, icon)
    @ccall libsdl3.SDL_SetWindowIcon(window::Ptr{SDL_Window}, icon::Ptr{SDL_Surface})::Bool
end

function SDL_SetWindowPosition(window, x, y)
    @ccall libsdl3.SDL_SetWindowPosition(window::Ptr{SDL_Window}, x::Cint, y::Cint)::Bool
end

function SDL_GetWindowPosition(window, x, y)
    @ccall libsdl3.SDL_GetWindowPosition(window::Ptr{SDL_Window}, x::Ptr{Cint}, y::Ptr{Cint})::Bool
end

function SDL_SetWindowSize(window, w, h)
    @ccall libsdl3.SDL_SetWindowSize(window::Ptr{SDL_Window}, w::Cint, h::Cint)::Bool
end

function SDL_GetWindowSize(window, w, h)
    @ccall libsdl3.SDL_GetWindowSize(window::Ptr{SDL_Window}, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function SDL_GetWindowSafeArea(window, rect)
    @ccall libsdl3.SDL_GetWindowSafeArea(window::Ptr{SDL_Window}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_SetWindowAspectRatio(window, min_aspect, max_aspect)
    @ccall libsdl3.SDL_SetWindowAspectRatio(window::Ptr{SDL_Window}, min_aspect::Cfloat, max_aspect::Cfloat)::Bool
end

function SDL_GetWindowAspectRatio(window, min_aspect, max_aspect)
    @ccall libsdl3.SDL_GetWindowAspectRatio(window::Ptr{SDL_Window}, min_aspect::Ptr{Cfloat}, max_aspect::Ptr{Cfloat})::Bool
end

function SDL_GetWindowBordersSize(window, top, left, bottom, right)
    @ccall libsdl3.SDL_GetWindowBordersSize(window::Ptr{SDL_Window}, top::Ptr{Cint}, left::Ptr{Cint}, bottom::Ptr{Cint}, right::Ptr{Cint})::Bool
end

function SDL_GetWindowSizeInPixels(window, w, h)
    @ccall libsdl3.SDL_GetWindowSizeInPixels(window::Ptr{SDL_Window}, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function SDL_SetWindowMinimumSize(window, min_w, min_h)
    @ccall libsdl3.SDL_SetWindowMinimumSize(window::Ptr{SDL_Window}, min_w::Cint, min_h::Cint)::Bool
end

function SDL_GetWindowMinimumSize(window, w, h)
    @ccall libsdl3.SDL_GetWindowMinimumSize(window::Ptr{SDL_Window}, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function SDL_SetWindowMaximumSize(window, max_w, max_h)
    @ccall libsdl3.SDL_SetWindowMaximumSize(window::Ptr{SDL_Window}, max_w::Cint, max_h::Cint)::Bool
end

function SDL_GetWindowMaximumSize(window, w, h)
    @ccall libsdl3.SDL_GetWindowMaximumSize(window::Ptr{SDL_Window}, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function SDL_SetWindowBordered(window, bordered)
    @ccall libsdl3.SDL_SetWindowBordered(window::Ptr{SDL_Window}, bordered::Bool)::Bool
end

function SDL_SetWindowResizable(window, resizable)
    @ccall libsdl3.SDL_SetWindowResizable(window::Ptr{SDL_Window}, resizable::Bool)::Bool
end

function SDL_SetWindowAlwaysOnTop(window, on_top)
    @ccall libsdl3.SDL_SetWindowAlwaysOnTop(window::Ptr{SDL_Window}, on_top::Bool)::Bool
end

function SDL_SetWindowFillDocument(window, fill)
    @ccall libsdl3.SDL_SetWindowFillDocument(window::Ptr{SDL_Window}, fill::Bool)::Bool
end

function SDL_ShowWindow(window)
    @ccall libsdl3.SDL_ShowWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_HideWindow(window)
    @ccall libsdl3.SDL_HideWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_RaiseWindow(window)
    @ccall libsdl3.SDL_RaiseWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_MaximizeWindow(window)
    @ccall libsdl3.SDL_MaximizeWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_MinimizeWindow(window)
    @ccall libsdl3.SDL_MinimizeWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_RestoreWindow(window)
    @ccall libsdl3.SDL_RestoreWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_SetWindowFullscreen(window, fullscreen)
    @ccall libsdl3.SDL_SetWindowFullscreen(window::Ptr{SDL_Window}, fullscreen::Bool)::Bool
end

function SDL_SyncWindow(window)
    @ccall libsdl3.SDL_SyncWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_WindowHasSurface(window)
    @ccall libsdl3.SDL_WindowHasSurface(window::Ptr{SDL_Window})::Bool
end

function SDL_GetWindowSurface(window)
    @ccall libsdl3.SDL_GetWindowSurface(window::Ptr{SDL_Window})::Ptr{SDL_Surface}
end

function SDL_SetWindowSurfaceVSync(window, vsync)
    @ccall libsdl3.SDL_SetWindowSurfaceVSync(window::Ptr{SDL_Window}, vsync::Cint)::Bool
end

function SDL_GetWindowSurfaceVSync(window, vsync)
    @ccall libsdl3.SDL_GetWindowSurfaceVSync(window::Ptr{SDL_Window}, vsync::Ptr{Cint})::Bool
end

function SDL_UpdateWindowSurface(window)
    @ccall libsdl3.SDL_UpdateWindowSurface(window::Ptr{SDL_Window})::Bool
end

function SDL_UpdateWindowSurfaceRects(window, rects, numrects)
    @ccall libsdl3.SDL_UpdateWindowSurfaceRects(window::Ptr{SDL_Window}, rects::Ptr{SDL_Rect}, numrects::Cint)::Bool
end

function SDL_DestroyWindowSurface(window)
    @ccall libsdl3.SDL_DestroyWindowSurface(window::Ptr{SDL_Window})::Bool
end

function SDL_SetWindowKeyboardGrab(window, grabbed)
    @ccall libsdl3.SDL_SetWindowKeyboardGrab(window::Ptr{SDL_Window}, grabbed::Bool)::Bool
end

function SDL_SetWindowMouseGrab(window, grabbed)
    @ccall libsdl3.SDL_SetWindowMouseGrab(window::Ptr{SDL_Window}, grabbed::Bool)::Bool
end

function SDL_GetWindowKeyboardGrab(window)
    @ccall libsdl3.SDL_GetWindowKeyboardGrab(window::Ptr{SDL_Window})::Bool
end

function SDL_GetWindowMouseGrab(window)
    @ccall libsdl3.SDL_GetWindowMouseGrab(window::Ptr{SDL_Window})::Bool
end

function SDL_GetGrabbedWindow()
    @ccall libsdl3.SDL_GetGrabbedWindow()::Ptr{SDL_Window}
end

function SDL_SetWindowMouseRect(window, rect)
    @ccall libsdl3.SDL_SetWindowMouseRect(window::Ptr{SDL_Window}, rect::Ptr{SDL_Rect})::Bool
end

function SDL_GetWindowMouseRect(window)
    @ccall libsdl3.SDL_GetWindowMouseRect(window::Ptr{SDL_Window})::Ptr{SDL_Rect}
end

function SDL_SetWindowOpacity(window, opacity)
    @ccall libsdl3.SDL_SetWindowOpacity(window::Ptr{SDL_Window}, opacity::Cfloat)::Bool
end

function SDL_GetWindowOpacity(window)
    @ccall libsdl3.SDL_GetWindowOpacity(window::Ptr{SDL_Window})::Cfloat
end

function SDL_SetWindowParent(window, parent)
    @ccall libsdl3.SDL_SetWindowParent(window::Ptr{SDL_Window}, parent::Ptr{SDL_Window})::Bool
end

function SDL_SetWindowModal(window, modal)
    @ccall libsdl3.SDL_SetWindowModal(window::Ptr{SDL_Window}, modal::Bool)::Bool
end

function SDL_SetWindowFocusable(window, focusable)
    @ccall libsdl3.SDL_SetWindowFocusable(window::Ptr{SDL_Window}, focusable::Bool)::Bool
end

function SDL_ShowWindowSystemMenu(window, x, y)
    @ccall libsdl3.SDL_ShowWindowSystemMenu(window::Ptr{SDL_Window}, x::Cint, y::Cint)::Bool
end

const SDL_HitTestResult = UInt32
const SDL_HITTEST_NORMAL = 0 % UInt32
const SDL_HITTEST_DRAGGABLE = 1 % UInt32
const SDL_HITTEST_RESIZE_TOPLEFT = 2 % UInt32
const SDL_HITTEST_RESIZE_TOP = 3 % UInt32
const SDL_HITTEST_RESIZE_TOPRIGHT = 4 % UInt32
const SDL_HITTEST_RESIZE_RIGHT = 5 % UInt32
const SDL_HITTEST_RESIZE_BOTTOMRIGHT = 6 % UInt32
const SDL_HITTEST_RESIZE_BOTTOM = 7 % UInt32
const SDL_HITTEST_RESIZE_BOTTOMLEFT = 8 % UInt32
const SDL_HITTEST_RESIZE_LEFT = 9 % UInt32

# typedef SDL_HitTestResult ( SDLCALL * SDL_HitTest ) ( SDL_Window * win , const SDL_Point * area , void * data )
const SDL_HitTest = Ptr{Cvoid}

function SDL_SetWindowHitTest(window, callback, callback_data)
    @ccall libsdl3.SDL_SetWindowHitTest(window::Ptr{SDL_Window}, callback::SDL_HitTest, callback_data::Ptr{Cvoid})::Bool
end

function SDL_SetWindowShape(window, shape)
    @ccall libsdl3.SDL_SetWindowShape(window::Ptr{SDL_Window}, shape::Ptr{SDL_Surface})::Bool
end

function SDL_FlashWindow(window, operation)
    @ccall libsdl3.SDL_FlashWindow(window::Ptr{SDL_Window}, operation::SDL_FlashOperation)::Bool
end

function SDL_SetWindowProgressState(window, state)
    @ccall libsdl3.SDL_SetWindowProgressState(window::Ptr{SDL_Window}, state::SDL_ProgressState)::Bool
end

function SDL_GetWindowProgressState(window)
    @ccall libsdl3.SDL_GetWindowProgressState(window::Ptr{SDL_Window})::SDL_ProgressState
end

function SDL_SetWindowProgressValue(window, value)
    @ccall libsdl3.SDL_SetWindowProgressValue(window::Ptr{SDL_Window}, value::Cfloat)::Bool
end

function SDL_GetWindowProgressValue(window)
    @ccall libsdl3.SDL_GetWindowProgressValue(window::Ptr{SDL_Window})::Cfloat
end

function SDL_DestroyWindow(window)
    @ccall libsdl3.SDL_DestroyWindow(window::Ptr{SDL_Window})::Cvoid
end

function SDL_ScreenSaverEnabled()
    @ccall libsdl3.SDL_ScreenSaverEnabled()::Bool
end

function SDL_EnableScreenSaver()
    @ccall libsdl3.SDL_EnableScreenSaver()::Bool
end

function SDL_DisableScreenSaver()
    @ccall libsdl3.SDL_DisableScreenSaver()::Bool
end

function SDL_GL_LoadLibrary(path)
    @ccall libsdl3.SDL_GL_LoadLibrary(path::Ptr{Cchar})::Bool
end

function SDL_GL_GetProcAddress(proc)
    @ccall libsdl3.SDL_GL_GetProcAddress(proc::Ptr{Cchar})::SDL_FunctionPointer
end

function SDL_EGL_GetProcAddress(proc)
    @ccall libsdl3.SDL_EGL_GetProcAddress(proc::Ptr{Cchar})::SDL_FunctionPointer
end

function SDL_GL_UnloadLibrary()
    @ccall libsdl3.SDL_GL_UnloadLibrary()::Cvoid
end

function SDL_GL_ExtensionSupported(extension)
    @ccall libsdl3.SDL_GL_ExtensionSupported(extension::Ptr{Cchar})::Bool
end

function SDL_GL_ResetAttributes()
    @ccall libsdl3.SDL_GL_ResetAttributes()::Cvoid
end

function SDL_GL_SetAttribute(attr, value)
    @ccall libsdl3.SDL_GL_SetAttribute(attr::SDL_GLAttr, value::Cint)::Bool
end

function SDL_GL_GetAttribute(attr, value)
    @ccall libsdl3.SDL_GL_GetAttribute(attr::SDL_GLAttr, value::Ptr{Cint})::Bool
end

function SDL_GL_CreateContext(window)
    @ccall libsdl3.SDL_GL_CreateContext(window::Ptr{SDL_Window})::SDL_GLContext
end

function SDL_GL_MakeCurrent(window, context)
    @ccall libsdl3.SDL_GL_MakeCurrent(window::Ptr{SDL_Window}, context::SDL_GLContext)::Bool
end

function SDL_GL_GetCurrentWindow()
    @ccall libsdl3.SDL_GL_GetCurrentWindow()::Ptr{SDL_Window}
end

function SDL_GL_GetCurrentContext()
    @ccall libsdl3.SDL_GL_GetCurrentContext()::SDL_GLContext
end

function SDL_EGL_GetCurrentDisplay()
    @ccall libsdl3.SDL_EGL_GetCurrentDisplay()::SDL_EGLDisplay
end

function SDL_EGL_GetCurrentConfig()
    @ccall libsdl3.SDL_EGL_GetCurrentConfig()::SDL_EGLConfig
end

function SDL_EGL_GetWindowSurface(window)
    @ccall libsdl3.SDL_EGL_GetWindowSurface(window::Ptr{SDL_Window})::SDL_EGLSurface
end

function SDL_EGL_SetAttributeCallbacks(platformAttribCallback, surfaceAttribCallback, contextAttribCallback, userdata)
    @ccall libsdl3.SDL_EGL_SetAttributeCallbacks(platformAttribCallback::SDL_EGLAttribArrayCallback, surfaceAttribCallback::SDL_EGLIntArrayCallback, contextAttribCallback::SDL_EGLIntArrayCallback, userdata::Ptr{Cvoid})::Cvoid
end

function SDL_GL_SetSwapInterval(interval)
    @ccall libsdl3.SDL_GL_SetSwapInterval(interval::Cint)::Bool
end

function SDL_GL_GetSwapInterval(interval)
    @ccall libsdl3.SDL_GL_GetSwapInterval(interval::Ptr{Cint})::Bool
end

function SDL_GL_SwapWindow(window)
    @ccall libsdl3.SDL_GL_SwapWindow(window::Ptr{SDL_Window})::Bool
end

function SDL_GL_DestroyContext(context)
    @ccall libsdl3.SDL_GL_DestroyContext(context::SDL_GLContext)::Bool
end

function TTF_Version()
    @ccall libsdl3_ttf.TTF_Version()::Cint
end

function TTF_GetFreeTypeVersion(major, minor, patch)
    @ccall libsdl3_ttf.TTF_GetFreeTypeVersion(major::Ptr{Cint}, minor::Ptr{Cint}, patch::Ptr{Cint})::Cvoid
end

function TTF_GetHarfBuzzVersion(major, minor, patch)
    @ccall libsdl3_ttf.TTF_GetHarfBuzzVersion(major::Ptr{Cint}, minor::Ptr{Cint}, patch::Ptr{Cint})::Cvoid
end

mutable struct TTF_Font end

function TTF_Init()
    @ccall libsdl3_ttf.TTF_Init()::Bool
end

function TTF_OpenFont(file, ptsize)
    @ccall libsdl3_ttf.TTF_OpenFont(file::Ptr{Cchar}, ptsize::Cfloat)::Ptr{TTF_Font}
end

function TTF_OpenFontIO(src, closeio, ptsize)
    @ccall libsdl3_ttf.TTF_OpenFontIO(src::Ptr{SDL_IOStream}, closeio::Bool, ptsize::Cfloat)::Ptr{TTF_Font}
end

function TTF_OpenFontWithProperties(props)
    @ccall libsdl3_ttf.TTF_OpenFontWithProperties(props::SDL_PropertiesID)::Ptr{TTF_Font}
end

function TTF_CopyFont(existing_font)
    @ccall libsdl3_ttf.TTF_CopyFont(existing_font::Ptr{TTF_Font})::Ptr{TTF_Font}
end

function TTF_GetFontProperties(font)
    @ccall libsdl3_ttf.TTF_GetFontProperties(font::Ptr{TTF_Font})::SDL_PropertiesID
end

function TTF_GetFontGeneration(font)
    @ccall libsdl3_ttf.TTF_GetFontGeneration(font::Ptr{TTF_Font})::Uint32
end

function TTF_AddFallbackFont(font, fallback)
    @ccall libsdl3_ttf.TTF_AddFallbackFont(font::Ptr{TTF_Font}, fallback::Ptr{TTF_Font})::Bool
end

function TTF_RemoveFallbackFont(font, fallback)
    @ccall libsdl3_ttf.TTF_RemoveFallbackFont(font::Ptr{TTF_Font}, fallback::Ptr{TTF_Font})::Cvoid
end

function TTF_ClearFallbackFonts(font)
    @ccall libsdl3_ttf.TTF_ClearFallbackFonts(font::Ptr{TTF_Font})::Cvoid
end

function TTF_SetFontSize(font, ptsize)
    @ccall libsdl3_ttf.TTF_SetFontSize(font::Ptr{TTF_Font}, ptsize::Cfloat)::Bool
end

function TTF_SetFontSizeDPI(font, ptsize, hdpi, vdpi)
    @ccall libsdl3_ttf.TTF_SetFontSizeDPI(font::Ptr{TTF_Font}, ptsize::Cfloat, hdpi::Cint, vdpi::Cint)::Bool
end

function TTF_GetFontSize(font)
    @ccall libsdl3_ttf.TTF_GetFontSize(font::Ptr{TTF_Font})::Cfloat
end

function TTF_GetFontDPI(font, hdpi, vdpi)
    @ccall libsdl3_ttf.TTF_GetFontDPI(font::Ptr{TTF_Font}, hdpi::Ptr{Cint}, vdpi::Ptr{Cint})::Bool
end

const TTF_FontStyleFlags = Uint32

function TTF_SetFontStyle(font, style)
    @ccall libsdl3_ttf.TTF_SetFontStyle(font::Ptr{TTF_Font}, style::TTF_FontStyleFlags)::Cvoid
end

function TTF_GetFontStyle(font)
    @ccall libsdl3_ttf.TTF_GetFontStyle(font::Ptr{TTF_Font})::TTF_FontStyleFlags
end

function TTF_SetFontOutline(font, outline)
    @ccall libsdl3_ttf.TTF_SetFontOutline(font::Ptr{TTF_Font}, outline::Cint)::Bool
end

function TTF_GetFontOutline(font)
    @ccall libsdl3_ttf.TTF_GetFontOutline(font::Ptr{TTF_Font})::Cint
end

const TTF_HintingFlags = Int32
const TTF_HINTING_INVALID = -1 % Int32
const TTF_HINTING_NORMAL = 0 % Int32
const TTF_HINTING_LIGHT = 1 % Int32
const TTF_HINTING_MONO = 2 % Int32
const TTF_HINTING_NONE = 3 % Int32
const TTF_HINTING_LIGHT_SUBPIXEL = 4 % Int32

function TTF_SetFontHinting(font, hinting)
    @ccall libsdl3_ttf.TTF_SetFontHinting(font::Ptr{TTF_Font}, hinting::TTF_HintingFlags)::Cvoid
end

function TTF_GetNumFontFaces(font)
    @ccall libsdl3_ttf.TTF_GetNumFontFaces(font::Ptr{TTF_Font})::Cint
end

function TTF_GetFontHinting(font)
    @ccall libsdl3_ttf.TTF_GetFontHinting(font::Ptr{TTF_Font})::TTF_HintingFlags
end

function TTF_SetFontSDF(font, enabled)
    @ccall libsdl3_ttf.TTF_SetFontSDF(font::Ptr{TTF_Font}, enabled::Bool)::Bool
end

function TTF_GetFontSDF(font)
    @ccall libsdl3_ttf.TTF_GetFontSDF(font::Ptr{TTF_Font})::Bool
end

function TTF_GetFontWeight(font)
    @ccall libsdl3_ttf.TTF_GetFontWeight(font::Ptr{TTF_Font})::Cint
end

const TTF_HorizontalAlignment = Int32
const TTF_HORIZONTAL_ALIGN_INVALID = -1 % Int32
const TTF_HORIZONTAL_ALIGN_LEFT = 0 % Int32
const TTF_HORIZONTAL_ALIGN_CENTER = 1 % Int32
const TTF_HORIZONTAL_ALIGN_RIGHT = 2 % Int32

function TTF_SetFontWrapAlignment(font, align)
    @ccall libsdl3_ttf.TTF_SetFontWrapAlignment(font::Ptr{TTF_Font}, align::TTF_HorizontalAlignment)::Cvoid
end

function TTF_GetFontWrapAlignment(font)
    @ccall libsdl3_ttf.TTF_GetFontWrapAlignment(font::Ptr{TTF_Font})::TTF_HorizontalAlignment
end

function TTF_GetFontHeight(font)
    @ccall libsdl3_ttf.TTF_GetFontHeight(font::Ptr{TTF_Font})::Cint
end

function TTF_GetFontAscent(font)
    @ccall libsdl3_ttf.TTF_GetFontAscent(font::Ptr{TTF_Font})::Cint
end

function TTF_GetFontDescent(font)
    @ccall libsdl3_ttf.TTF_GetFontDescent(font::Ptr{TTF_Font})::Cint
end

function TTF_SetFontLineSkip(font, lineskip)
    @ccall libsdl3_ttf.TTF_SetFontLineSkip(font::Ptr{TTF_Font}, lineskip::Cint)::Cvoid
end

function TTF_GetFontLineSkip(font)
    @ccall libsdl3_ttf.TTF_GetFontLineSkip(font::Ptr{TTF_Font})::Cint
end

function TTF_SetFontKerning(font, enabled)
    @ccall libsdl3_ttf.TTF_SetFontKerning(font::Ptr{TTF_Font}, enabled::Bool)::Cvoid
end

function TTF_GetFontKerning(font)
    @ccall libsdl3_ttf.TTF_GetFontKerning(font::Ptr{TTF_Font})::Bool
end

function TTF_FontIsFixedWidth(font)
    @ccall libsdl3_ttf.TTF_FontIsFixedWidth(font::Ptr{TTF_Font})::Bool
end

function TTF_FontIsScalable(font)
    @ccall libsdl3_ttf.TTF_FontIsScalable(font::Ptr{TTF_Font})::Bool
end

function TTF_GetFontFamilyName(font)
    @ccall libsdl3_ttf.TTF_GetFontFamilyName(font::Ptr{TTF_Font})::Ptr{Cchar}
end

function TTF_GetFontStyleName(font)
    @ccall libsdl3_ttf.TTF_GetFontStyleName(font::Ptr{TTF_Font})::Ptr{Cchar}
end

const TTF_Direction = UInt32
const TTF_DIRECTION_INVALID = 0 % UInt32
const TTF_DIRECTION_LTR = 4 % UInt32
const TTF_DIRECTION_RTL = 5 % UInt32
const TTF_DIRECTION_TTB = 6 % UInt32
const TTF_DIRECTION_BTT = 7 % UInt32

function TTF_SetFontDirection(font, direction)
    @ccall libsdl3_ttf.TTF_SetFontDirection(font::Ptr{TTF_Font}, direction::TTF_Direction)::Bool
end

function TTF_GetFontDirection(font)
    @ccall libsdl3_ttf.TTF_GetFontDirection(font::Ptr{TTF_Font})::TTF_Direction
end

function TTF_StringToTag(string)
    @ccall libsdl3_ttf.TTF_StringToTag(string::Ptr{Cchar})::Uint32
end

function TTF_TagToString(tag, string, size)
    @ccall libsdl3_ttf.TTF_TagToString(tag::Uint32, string::Ptr{Cchar}, size::Csize_t)::Cvoid
end

function TTF_SetFontScript(font, script)
    @ccall libsdl3_ttf.TTF_SetFontScript(font::Ptr{TTF_Font}, script::Uint32)::Bool
end

function TTF_GetFontScript(font)
    @ccall libsdl3_ttf.TTF_GetFontScript(font::Ptr{TTF_Font})::Uint32
end

function TTF_GetGlyphScript(ch)
    @ccall libsdl3_ttf.TTF_GetGlyphScript(ch::Uint32)::Uint32
end

function TTF_SetFontLanguage(font, language_bcp47)
    @ccall libsdl3_ttf.TTF_SetFontLanguage(font::Ptr{TTF_Font}, language_bcp47::Ptr{Cchar})::Bool
end

function TTF_FontHasGlyph(font, ch)
    @ccall libsdl3_ttf.TTF_FontHasGlyph(font::Ptr{TTF_Font}, ch::Uint32)::Bool
end

const TTF_ImageType = UInt32
const TTF_IMAGE_INVALID = 0 % UInt32
const TTF_IMAGE_ALPHA = 1 % UInt32
const TTF_IMAGE_COLOR = 2 % UInt32
const TTF_IMAGE_SDF = 3 % UInt32

function TTF_GetGlyphImage(font, ch, image_type)
    @ccall libsdl3_ttf.TTF_GetGlyphImage(font::Ptr{TTF_Font}, ch::Uint32, image_type::Ptr{TTF_ImageType})::Ptr{SDL_Surface}
end

function TTF_GetGlyphImageForIndex(font, glyph_index, image_type)
    @ccall libsdl3_ttf.TTF_GetGlyphImageForIndex(font::Ptr{TTF_Font}, glyph_index::Uint32, image_type::Ptr{TTF_ImageType})::Ptr{SDL_Surface}
end

function TTF_GetGlyphMetrics(font, ch, minx, maxx, miny, maxy, advance)
    @ccall libsdl3_ttf.TTF_GetGlyphMetrics(font::Ptr{TTF_Font}, ch::Uint32, minx::Ptr{Cint}, maxx::Ptr{Cint}, miny::Ptr{Cint}, maxy::Ptr{Cint}, advance::Ptr{Cint})::Bool
end

function TTF_GetGlyphKerning(font, previous_ch, ch, kerning)
    @ccall libsdl3_ttf.TTF_GetGlyphKerning(font::Ptr{TTF_Font}, previous_ch::Uint32, ch::Uint32, kerning::Ptr{Cint})::Bool
end

function TTF_GetStringSize(font, text, length, w, h)
    @ccall libsdl3_ttf.TTF_GetStringSize(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function TTF_GetStringSizeWrapped(font, text, length, wrap_width, w, h)
    @ccall libsdl3_ttf.TTF_GetStringSizeWrapped(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, wrap_width::Cint, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

function TTF_MeasureString(font, text, length, max_width, measured_width, measured_length)
    @ccall libsdl3_ttf.TTF_MeasureString(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, max_width::Cint, measured_width::Ptr{Cint}, measured_length::Ptr{Csize_t})::Bool
end

function TTF_RenderText_Solid(font, text, length, fg)
    @ccall libsdl3_ttf.TTF_RenderText_Solid(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color)::Ptr{SDL_Surface}
end

function TTF_RenderText_Solid_Wrapped(font, text, length, fg, wrapLength)
    @ccall libsdl3_ttf.TTF_RenderText_Solid_Wrapped(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color, wrapLength::Cint)::Ptr{SDL_Surface}
end

function TTF_RenderGlyph_Solid(font, ch, fg)
    @ccall libsdl3_ttf.TTF_RenderGlyph_Solid(font::Ptr{TTF_Font}, ch::Uint32, fg::SDL_Color)::Ptr{SDL_Surface}
end

function TTF_RenderText_Shaded(font, text, length, fg, bg)
    @ccall libsdl3_ttf.TTF_RenderText_Shaded(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color, bg::SDL_Color)::Ptr{SDL_Surface}
end

function TTF_RenderText_Shaded_Wrapped(font, text, length, fg, bg, wrap_width)
    @ccall libsdl3_ttf.TTF_RenderText_Shaded_Wrapped(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color, bg::SDL_Color, wrap_width::Cint)::Ptr{SDL_Surface}
end

function TTF_RenderGlyph_Shaded(font, ch, fg, bg)
    @ccall libsdl3_ttf.TTF_RenderGlyph_Shaded(font::Ptr{TTF_Font}, ch::Uint32, fg::SDL_Color, bg::SDL_Color)::Ptr{SDL_Surface}
end

function TTF_RenderText_Blended(font, text, length, fg)
    @ccall libsdl3_ttf.TTF_RenderText_Blended(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color)::Ptr{SDL_Surface}
end

function TTF_RenderText_Blended_Wrapped(font, text, length, fg, wrap_width)
    @ccall libsdl3_ttf.TTF_RenderText_Blended_Wrapped(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color, wrap_width::Cint)::Ptr{SDL_Surface}
end

function TTF_RenderGlyph_Blended(font, ch, fg)
    @ccall libsdl3_ttf.TTF_RenderGlyph_Blended(font::Ptr{TTF_Font}, ch::Uint32, fg::SDL_Color)::Ptr{SDL_Surface}
end

function TTF_RenderText_LCD(font, text, length, fg, bg)
    @ccall libsdl3_ttf.TTF_RenderText_LCD(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color, bg::SDL_Color)::Ptr{SDL_Surface}
end

function TTF_RenderText_LCD_Wrapped(font, text, length, fg, bg, wrap_width)
    @ccall libsdl3_ttf.TTF_RenderText_LCD_Wrapped(font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t, fg::SDL_Color, bg::SDL_Color, wrap_width::Cint)::Ptr{SDL_Surface}
end

function TTF_RenderGlyph_LCD(font, ch, fg, bg)
    @ccall libsdl3_ttf.TTF_RenderGlyph_LCD(font::Ptr{TTF_Font}, ch::Uint32, fg::SDL_Color, bg::SDL_Color)::Ptr{SDL_Surface}
end

mutable struct TTF_TextEngine end

mutable struct TTF_TextData end

struct TTF_Text
    text::Ptr{Cchar}
    num_lines::Cint
    refcount::Cint
    internal::Ptr{TTF_TextData}
end

function TTF_CreateSurfaceTextEngine()
    @ccall libsdl3_ttf.TTF_CreateSurfaceTextEngine()::Ptr{TTF_TextEngine}
end

function TTF_DrawSurfaceText(text, x, y, surface)
    @ccall libsdl3_ttf.TTF_DrawSurfaceText(text::Ptr{TTF_Text}, x::Cint, y::Cint, surface::Ptr{SDL_Surface})::Bool
end

function TTF_DestroySurfaceTextEngine(engine)
    @ccall libsdl3_ttf.TTF_DestroySurfaceTextEngine(engine::Ptr{TTF_TextEngine})::Cvoid
end

function TTF_CreateRendererTextEngine(renderer)
    @ccall libsdl3_ttf.TTF_CreateRendererTextEngine(renderer::Ptr{SDL_Renderer})::Ptr{TTF_TextEngine}
end

function TTF_CreateRendererTextEngineWithProperties(props)
    @ccall libsdl3_ttf.TTF_CreateRendererTextEngineWithProperties(props::SDL_PropertiesID)::Ptr{TTF_TextEngine}
end

function TTF_DrawRendererText(text, x, y)
    @ccall libsdl3_ttf.TTF_DrawRendererText(text::Ptr{TTF_Text}, x::Cfloat, y::Cfloat)::Bool
end

function TTF_DestroyRendererTextEngine(engine)
    @ccall libsdl3_ttf.TTF_DestroyRendererTextEngine(engine::Ptr{TTF_TextEngine})::Cvoid
end

function TTF_CreateGPUTextEngine(device)
    @ccall libsdl3_ttf.TTF_CreateGPUTextEngine(device::Ptr{SDL_GPUDevice})::Ptr{TTF_TextEngine}
end

function TTF_CreateGPUTextEngineWithProperties(props)
    @ccall libsdl3_ttf.TTF_CreateGPUTextEngineWithProperties(props::SDL_PropertiesID)::Ptr{TTF_TextEngine}
end

struct TTF_GPUAtlasDrawSequence
    atlas_texture::Ptr{SDL_GPUTexture}
    xy::Ptr{SDL_FPoint}
    uv::Ptr{SDL_FPoint}
    num_vertices::Cint
    indices::Ptr{Cint}
    num_indices::Cint
    image_type::TTF_ImageType
    next::Ptr{TTF_GPUAtlasDrawSequence}
end

function TTF_GetGPUTextDrawData(text)
    @ccall libsdl3_ttf.TTF_GetGPUTextDrawData(text::Ptr{TTF_Text})::Ptr{TTF_GPUAtlasDrawSequence}
end

function TTF_DestroyGPUTextEngine(engine)
    @ccall libsdl3_ttf.TTF_DestroyGPUTextEngine(engine::Ptr{TTF_TextEngine})::Cvoid
end

const TTF_GPUTextEngineWinding = Int32
const TTF_GPU_TEXTENGINE_WINDING_INVALID = -1 % Int32
const TTF_GPU_TEXTENGINE_WINDING_CLOCKWISE = 0 % Int32
const TTF_GPU_TEXTENGINE_WINDING_COUNTER_CLOCKWISE = 1 % Int32

function TTF_SetGPUTextEngineWinding(engine, winding)
    @ccall libsdl3_ttf.TTF_SetGPUTextEngineWinding(engine::Ptr{TTF_TextEngine}, winding::TTF_GPUTextEngineWinding)::Cvoid
end

function TTF_GetGPUTextEngineWinding(engine)
    @ccall libsdl3_ttf.TTF_GetGPUTextEngineWinding(engine::Ptr{TTF_TextEngine})::TTF_GPUTextEngineWinding
end

function TTF_CreateText(engine, font, text, length)
    @ccall libsdl3_ttf.TTF_CreateText(engine::Ptr{TTF_TextEngine}, font::Ptr{TTF_Font}, text::Ptr{Cchar}, length::Csize_t)::Ptr{TTF_Text}
end

function TTF_GetTextProperties(text)
    @ccall libsdl3_ttf.TTF_GetTextProperties(text::Ptr{TTF_Text})::SDL_PropertiesID
end

function TTF_SetTextEngine(text, engine)
    @ccall libsdl3_ttf.TTF_SetTextEngine(text::Ptr{TTF_Text}, engine::Ptr{TTF_TextEngine})::Bool
end

function TTF_GetTextEngine(text)
    @ccall libsdl3_ttf.TTF_GetTextEngine(text::Ptr{TTF_Text})::Ptr{TTF_TextEngine}
end

function TTF_SetTextFont(text, font)
    @ccall libsdl3_ttf.TTF_SetTextFont(text::Ptr{TTF_Text}, font::Ptr{TTF_Font})::Bool
end

function TTF_GetTextFont(text)
    @ccall libsdl3_ttf.TTF_GetTextFont(text::Ptr{TTF_Text})::Ptr{TTF_Font}
end

function TTF_SetTextDirection(text, direction)
    @ccall libsdl3_ttf.TTF_SetTextDirection(text::Ptr{TTF_Text}, direction::TTF_Direction)::Bool
end

function TTF_GetTextDirection(text)
    @ccall libsdl3_ttf.TTF_GetTextDirection(text::Ptr{TTF_Text})::TTF_Direction
end

function TTF_SetTextScript(text, script)
    @ccall libsdl3_ttf.TTF_SetTextScript(text::Ptr{TTF_Text}, script::Uint32)::Bool
end

function TTF_GetTextScript(text)
    @ccall libsdl3_ttf.TTF_GetTextScript(text::Ptr{TTF_Text})::Uint32
end

function TTF_SetTextColor(text, r, g, b, a)
    @ccall libsdl3_ttf.TTF_SetTextColor(text::Ptr{TTF_Text}, r::Uint8, g::Uint8, b::Uint8, a::Uint8)::Bool
end

function TTF_SetTextColorFloat(text, r, g, b, a)
    @ccall libsdl3_ttf.TTF_SetTextColorFloat(text::Ptr{TTF_Text}, r::Cfloat, g::Cfloat, b::Cfloat, a::Cfloat)::Bool
end

function TTF_GetTextColor(text, r, g, b, a)
    @ccall libsdl3_ttf.TTF_GetTextColor(text::Ptr{TTF_Text}, r::Ptr{Uint8}, g::Ptr{Uint8}, b::Ptr{Uint8}, a::Ptr{Uint8})::Bool
end

function TTF_GetTextColorFloat(text, r, g, b, a)
    @ccall libsdl3_ttf.TTF_GetTextColorFloat(text::Ptr{TTF_Text}, r::Ptr{Cfloat}, g::Ptr{Cfloat}, b::Ptr{Cfloat}, a::Ptr{Cfloat})::Bool
end

function TTF_SetTextPosition(text, x, y)
    @ccall libsdl3_ttf.TTF_SetTextPosition(text::Ptr{TTF_Text}, x::Cint, y::Cint)::Bool
end

function TTF_GetTextPosition(text, x, y)
    @ccall libsdl3_ttf.TTF_GetTextPosition(text::Ptr{TTF_Text}, x::Ptr{Cint}, y::Ptr{Cint})::Bool
end

function TTF_SetTextWrapWidth(text, wrap_width)
    @ccall libsdl3_ttf.TTF_SetTextWrapWidth(text::Ptr{TTF_Text}, wrap_width::Cint)::Bool
end

function TTF_GetTextWrapWidth(text, wrap_width)
    @ccall libsdl3_ttf.TTF_GetTextWrapWidth(text::Ptr{TTF_Text}, wrap_width::Ptr{Cint})::Bool
end

function TTF_SetTextWrapWhitespaceVisible(text, visible)
    @ccall libsdl3_ttf.TTF_SetTextWrapWhitespaceVisible(text::Ptr{TTF_Text}, visible::Bool)::Bool
end

function TTF_TextWrapWhitespaceVisible(text)
    @ccall libsdl3_ttf.TTF_TextWrapWhitespaceVisible(text::Ptr{TTF_Text})::Bool
end

function TTF_SetTextString(text, string, length)
    @ccall libsdl3_ttf.TTF_SetTextString(text::Ptr{TTF_Text}, string::Ptr{Cchar}, length::Csize_t)::Bool
end

function TTF_InsertTextString(text, offset, string, length)
    @ccall libsdl3_ttf.TTF_InsertTextString(text::Ptr{TTF_Text}, offset::Cint, string::Ptr{Cchar}, length::Csize_t)::Bool
end

function TTF_AppendTextString(text, string, length)
    @ccall libsdl3_ttf.TTF_AppendTextString(text::Ptr{TTF_Text}, string::Ptr{Cchar}, length::Csize_t)::Bool
end

function TTF_DeleteTextString(text, offset, length)
    @ccall libsdl3_ttf.TTF_DeleteTextString(text::Ptr{TTF_Text}, offset::Cint, length::Cint)::Bool
end

function TTF_GetTextSize(text, w, h)
    @ccall libsdl3_ttf.TTF_GetTextSize(text::Ptr{TTF_Text}, w::Ptr{Cint}, h::Ptr{Cint})::Bool
end

const TTF_SubStringFlags = Uint32

struct TTF_SubString
    flags::TTF_SubStringFlags
    offset::Cint
    length::Cint
    line_index::Cint
    cluster_index::Cint
    rect::SDL_Rect
end

function TTF_GetTextSubString(text, offset, substring)
    @ccall libsdl3_ttf.TTF_GetTextSubString(text::Ptr{TTF_Text}, offset::Cint, substring::Ptr{TTF_SubString})::Bool
end

function TTF_GetTextSubStringForLine(text, line, substring)
    @ccall libsdl3_ttf.TTF_GetTextSubStringForLine(text::Ptr{TTF_Text}, line::Cint, substring::Ptr{TTF_SubString})::Bool
end

function TTF_GetTextSubStringsForRange(text, offset, length, count)
    @ccall libsdl3_ttf.TTF_GetTextSubStringsForRange(text::Ptr{TTF_Text}, offset::Cint, length::Cint, count::Ptr{Cint})::Ptr{Ptr{TTF_SubString}}
end

function TTF_GetTextSubStringForPoint(text, x, y, substring)
    @ccall libsdl3_ttf.TTF_GetTextSubStringForPoint(text::Ptr{TTF_Text}, x::Cint, y::Cint, substring::Ptr{TTF_SubString})::Bool
end

function TTF_GetPreviousTextSubString(text, substring, previous)
    @ccall libsdl3_ttf.TTF_GetPreviousTextSubString(text::Ptr{TTF_Text}, substring::Ptr{TTF_SubString}, previous::Ptr{TTF_SubString})::Bool
end

function TTF_GetNextTextSubString(text, substring, next)
    @ccall libsdl3_ttf.TTF_GetNextTextSubString(text::Ptr{TTF_Text}, substring::Ptr{TTF_SubString}, next::Ptr{TTF_SubString})::Bool
end

function TTF_UpdateText(text)
    @ccall libsdl3_ttf.TTF_UpdateText(text::Ptr{TTF_Text})::Bool
end

function TTF_DestroyText(text)
    @ccall libsdl3_ttf.TTF_DestroyText(text::Ptr{TTF_Text})::Cvoid
end

function TTF_CloseFont(font)
    @ccall libsdl3_ttf.TTF_CloseFont(font::Ptr{TTF_Font})::Cvoid
end

function TTF_Quit()
    @ccall libsdl3_ttf.TTF_Quit()::Cvoid
end

function TTF_WasInit()
    @ccall libsdl3_ttf.TTF_WasInit()::Cint
end

function IMG_Version()
    @ccall libsdl3_image.IMG_Version()::Cint
end

function IMG_Load(file)
    @ccall libsdl3_image.IMG_Load(file::Ptr{Cchar})::Ptr{SDL_Surface}
end

function IMG_Load_IO(src, closeio)
    @ccall libsdl3_image.IMG_Load_IO(src::Ptr{SDL_IOStream}, closeio::Bool)::Ptr{SDL_Surface}
end

function IMG_LoadTyped_IO(src, closeio, type)
    @ccall libsdl3_image.IMG_LoadTyped_IO(src::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar})::Ptr{SDL_Surface}
end

function IMG_LoadTexture(renderer, file)
    @ccall libsdl3_image.IMG_LoadTexture(renderer::Ptr{SDL_Renderer}, file::Ptr{Cchar})::Ptr{SDL_Texture}
end

function IMG_LoadTexture_IO(renderer, src, closeio)
    @ccall libsdl3_image.IMG_LoadTexture_IO(renderer::Ptr{SDL_Renderer}, src::Ptr{SDL_IOStream}, closeio::Bool)::Ptr{SDL_Texture}
end

function IMG_LoadTextureTyped_IO(renderer, src, closeio, type)
    @ccall libsdl3_image.IMG_LoadTextureTyped_IO(renderer::Ptr{SDL_Renderer}, src::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar})::Ptr{SDL_Texture}
end

function IMG_LoadGPUTexture(device, copy_pass, file, width, height)
    @ccall libsdl3_image.IMG_LoadGPUTexture(device::Ptr{SDL_GPUDevice}, copy_pass::Ptr{SDL_GPUCopyPass}, file::Ptr{Cchar}, width::Ptr{Cint}, height::Ptr{Cint})::Ptr{SDL_GPUTexture}
end

function IMG_LoadGPUTexture_IO(device, copy_pass, src, closeio, width, height)
    @ccall libsdl3_image.IMG_LoadGPUTexture_IO(device::Ptr{SDL_GPUDevice}, copy_pass::Ptr{SDL_GPUCopyPass}, src::Ptr{SDL_IOStream}, closeio::Bool, width::Ptr{Cint}, height::Ptr{Cint})::Ptr{SDL_GPUTexture}
end

function IMG_LoadGPUTextureTyped_IO(device, copy_pass, src, closeio, type, width, height)
    @ccall libsdl3_image.IMG_LoadGPUTextureTyped_IO(device::Ptr{SDL_GPUDevice}, copy_pass::Ptr{SDL_GPUCopyPass}, src::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar}, width::Ptr{Cint}, height::Ptr{Cint})::Ptr{SDL_GPUTexture}
end

function IMG_GetClipboardImage()
    @ccall libsdl3_image.IMG_GetClipboardImage()::Ptr{SDL_Surface}
end

function IMG_isANI(src)
    @ccall libsdl3_image.IMG_isANI(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isAVIF(src)
    @ccall libsdl3_image.IMG_isAVIF(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isCUR(src)
    @ccall libsdl3_image.IMG_isCUR(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isBMP(src)
    @ccall libsdl3_image.IMG_isBMP(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isGIF(src)
    @ccall libsdl3_image.IMG_isGIF(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isICO(src)
    @ccall libsdl3_image.IMG_isICO(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isJPG(src)
    @ccall libsdl3_image.IMG_isJPG(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isJXL(src)
    @ccall libsdl3_image.IMG_isJXL(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isLBM(src)
    @ccall libsdl3_image.IMG_isLBM(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isPCX(src)
    @ccall libsdl3_image.IMG_isPCX(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isPNG(src)
    @ccall libsdl3_image.IMG_isPNG(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isPNM(src)
    @ccall libsdl3_image.IMG_isPNM(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isQOI(src)
    @ccall libsdl3_image.IMG_isQOI(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isSVG(src)
    @ccall libsdl3_image.IMG_isSVG(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isTIF(src)
    @ccall libsdl3_image.IMG_isTIF(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isWEBP(src)
    @ccall libsdl3_image.IMG_isWEBP(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isXCF(src)
    @ccall libsdl3_image.IMG_isXCF(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isXPM(src)
    @ccall libsdl3_image.IMG_isXPM(src::Ptr{SDL_IOStream})::Bool
end

function IMG_isXV(src)
    @ccall libsdl3_image.IMG_isXV(src::Ptr{SDL_IOStream})::Bool
end

function IMG_LoadAVIF_IO(src)
    @ccall libsdl3_image.IMG_LoadAVIF_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadBMP_IO(src)
    @ccall libsdl3_image.IMG_LoadBMP_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadCUR_IO(src)
    @ccall libsdl3_image.IMG_LoadCUR_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadGIF_IO(src)
    @ccall libsdl3_image.IMG_LoadGIF_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadICO_IO(src)
    @ccall libsdl3_image.IMG_LoadICO_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadJPG_IO(src)
    @ccall libsdl3_image.IMG_LoadJPG_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadJXL_IO(src)
    @ccall libsdl3_image.IMG_LoadJXL_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadLBM_IO(src)
    @ccall libsdl3_image.IMG_LoadLBM_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadPCX_IO(src)
    @ccall libsdl3_image.IMG_LoadPCX_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadPNG_IO(src)
    @ccall libsdl3_image.IMG_LoadPNG_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadPNM_IO(src)
    @ccall libsdl3_image.IMG_LoadPNM_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadSVG_IO(src)
    @ccall libsdl3_image.IMG_LoadSVG_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadSizedSVG_IO(src, width, height)
    @ccall libsdl3_image.IMG_LoadSizedSVG_IO(src::Ptr{SDL_IOStream}, width::Cint, height::Cint)::Ptr{SDL_Surface}
end

function IMG_LoadQOI_IO(src)
    @ccall libsdl3_image.IMG_LoadQOI_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadTGA_IO(src)
    @ccall libsdl3_image.IMG_LoadTGA_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadTIF_IO(src)
    @ccall libsdl3_image.IMG_LoadTIF_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadWEBP_IO(src)
    @ccall libsdl3_image.IMG_LoadWEBP_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadXCF_IO(src)
    @ccall libsdl3_image.IMG_LoadXCF_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadXPM_IO(src)
    @ccall libsdl3_image.IMG_LoadXPM_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_LoadXV_IO(src)
    @ccall libsdl3_image.IMG_LoadXV_IO(src::Ptr{SDL_IOStream})::Ptr{SDL_Surface}
end

function IMG_ReadXPMFromArray(xpm)
    @ccall libsdl3_image.IMG_ReadXPMFromArray(xpm::Ptr{Ptr{Cchar}})::Ptr{SDL_Surface}
end

function IMG_ReadXPMFromArrayToRGB888(xpm)
    @ccall libsdl3_image.IMG_ReadXPMFromArrayToRGB888(xpm::Ptr{Ptr{Cchar}})::Ptr{SDL_Surface}
end

function IMG_Save(surface, file)
    @ccall libsdl3_image.IMG_Save(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function IMG_SaveTyped_IO(surface, dst, closeio, type)
    @ccall libsdl3_image.IMG_SaveTyped_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar})::Bool
end

function IMG_SaveAVIF(surface, file, quality)
    @ccall libsdl3_image.IMG_SaveAVIF(surface::Ptr{SDL_Surface}, file::Ptr{Cchar}, quality::Cint)::Bool
end

function IMG_SaveAVIF_IO(surface, dst, closeio, quality)
    @ccall libsdl3_image.IMG_SaveAVIF_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool, quality::Cint)::Bool
end

function IMG_SaveBMP(surface, file)
    @ccall libsdl3_image.IMG_SaveBMP(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function IMG_SaveBMP_IO(surface, dst, closeio)
    @ccall libsdl3_image.IMG_SaveBMP_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveCUR(surface, file)
    @ccall libsdl3_image.IMG_SaveCUR(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function IMG_SaveCUR_IO(surface, dst, closeio)
    @ccall libsdl3_image.IMG_SaveCUR_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveGIF(surface, file)
    @ccall libsdl3_image.IMG_SaveGIF(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function IMG_SaveGIF_IO(surface, dst, closeio)
    @ccall libsdl3_image.IMG_SaveGIF_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveICO(surface, file)
    @ccall libsdl3_image.IMG_SaveICO(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function IMG_SaveICO_IO(surface, dst, closeio)
    @ccall libsdl3_image.IMG_SaveICO_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveJPG(surface, file, quality)
    @ccall libsdl3_image.IMG_SaveJPG(surface::Ptr{SDL_Surface}, file::Ptr{Cchar}, quality::Cint)::Bool
end

function IMG_SaveJPG_IO(surface, dst, closeio, quality)
    @ccall libsdl3_image.IMG_SaveJPG_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool, quality::Cint)::Bool
end

function IMG_SavePNG(surface, file)
    @ccall libsdl3_image.IMG_SavePNG(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function IMG_SavePNG_IO(surface, dst, closeio)
    @ccall libsdl3_image.IMG_SavePNG_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveTGA(surface, file)
    @ccall libsdl3_image.IMG_SaveTGA(surface::Ptr{SDL_Surface}, file::Ptr{Cchar})::Bool
end

function IMG_SaveTGA_IO(surface, dst, closeio)
    @ccall libsdl3_image.IMG_SaveTGA_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveWEBP(surface, file, quality)
    @ccall libsdl3_image.IMG_SaveWEBP(surface::Ptr{SDL_Surface}, file::Ptr{Cchar}, quality::Cfloat)::Bool
end

function IMG_SaveWEBP_IO(surface, dst, closeio, quality)
    @ccall libsdl3_image.IMG_SaveWEBP_IO(surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool, quality::Cfloat)::Bool
end

struct IMG_Animation
    w::Cint
    h::Cint
    count::Cint
    frames::Ptr{Ptr{SDL_Surface}}
    delays::Ptr{Cint}
end

function IMG_LoadAnimation(file)
    @ccall libsdl3_image.IMG_LoadAnimation(file::Ptr{Cchar})::Ptr{IMG_Animation}
end

function IMG_LoadAnimation_IO(src, closeio)
    @ccall libsdl3_image.IMG_LoadAnimation_IO(src::Ptr{SDL_IOStream}, closeio::Bool)::Ptr{IMG_Animation}
end

function IMG_LoadAnimationTyped_IO(src, closeio, type)
    @ccall libsdl3_image.IMG_LoadAnimationTyped_IO(src::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar})::Ptr{IMG_Animation}
end

function IMG_LoadANIAnimation_IO(src)
    @ccall libsdl3_image.IMG_LoadANIAnimation_IO(src::Ptr{SDL_IOStream})::Ptr{IMG_Animation}
end

function IMG_LoadAPNGAnimation_IO(src)
    @ccall libsdl3_image.IMG_LoadAPNGAnimation_IO(src::Ptr{SDL_IOStream})::Ptr{IMG_Animation}
end

function IMG_LoadAVIFAnimation_IO(src)
    @ccall libsdl3_image.IMG_LoadAVIFAnimation_IO(src::Ptr{SDL_IOStream})::Ptr{IMG_Animation}
end

function IMG_LoadGIFAnimation_IO(src)
    @ccall libsdl3_image.IMG_LoadGIFAnimation_IO(src::Ptr{SDL_IOStream})::Ptr{IMG_Animation}
end

function IMG_LoadWEBPAnimation_IO(src)
    @ccall libsdl3_image.IMG_LoadWEBPAnimation_IO(src::Ptr{SDL_IOStream})::Ptr{IMG_Animation}
end

function IMG_SaveAnimation(anim, file)
    @ccall libsdl3_image.IMG_SaveAnimation(anim::Ptr{IMG_Animation}, file::Ptr{Cchar})::Bool
end

function IMG_SaveAnimationTyped_IO(anim, dst, closeio, type)
    @ccall libsdl3_image.IMG_SaveAnimationTyped_IO(anim::Ptr{IMG_Animation}, dst::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar})::Bool
end

function IMG_SaveANIAnimation_IO(anim, dst, closeio)
    @ccall libsdl3_image.IMG_SaveANIAnimation_IO(anim::Ptr{IMG_Animation}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveAPNGAnimation_IO(anim, dst, closeio)
    @ccall libsdl3_image.IMG_SaveAPNGAnimation_IO(anim::Ptr{IMG_Animation}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveAVIFAnimation_IO(anim, dst, closeio, quality)
    @ccall libsdl3_image.IMG_SaveAVIFAnimation_IO(anim::Ptr{IMG_Animation}, dst::Ptr{SDL_IOStream}, closeio::Bool, quality::Cint)::Bool
end

function IMG_SaveGIFAnimation_IO(anim, dst, closeio)
    @ccall libsdl3_image.IMG_SaveGIFAnimation_IO(anim::Ptr{IMG_Animation}, dst::Ptr{SDL_IOStream}, closeio::Bool)::Bool
end

function IMG_SaveWEBPAnimation_IO(anim, dst, closeio, quality)
    @ccall libsdl3_image.IMG_SaveWEBPAnimation_IO(anim::Ptr{IMG_Animation}, dst::Ptr{SDL_IOStream}, closeio::Bool, quality::Cint)::Bool
end

function IMG_CreateAnimatedCursor(anim, hot_x, hot_y)
    @ccall libsdl3_image.IMG_CreateAnimatedCursor(anim::Ptr{IMG_Animation}, hot_x::Cint, hot_y::Cint)::Ptr{SDL_Cursor}
end

function IMG_FreeAnimation(anim)
    @ccall libsdl3_image.IMG_FreeAnimation(anim::Ptr{IMG_Animation})::Cvoid
end

mutable struct IMG_AnimationEncoder end

function IMG_CreateAnimationEncoder(file)
    @ccall libsdl3_image.IMG_CreateAnimationEncoder(file::Ptr{Cchar})::Ptr{IMG_AnimationEncoder}
end

function IMG_CreateAnimationEncoder_IO(dst, closeio, type)
    @ccall libsdl3_image.IMG_CreateAnimationEncoder_IO(dst::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar})::Ptr{IMG_AnimationEncoder}
end

function IMG_CreateAnimationEncoderWithProperties(props)
    @ccall libsdl3_image.IMG_CreateAnimationEncoderWithProperties(props::SDL_PropertiesID)::Ptr{IMG_AnimationEncoder}
end

function IMG_AddAnimationEncoderFrame(encoder, surface, duration)
    @ccall libsdl3_image.IMG_AddAnimationEncoderFrame(encoder::Ptr{IMG_AnimationEncoder}, surface::Ptr{SDL_Surface}, duration::Uint64)::Bool
end

function IMG_CloseAnimationEncoder(encoder)
    @ccall libsdl3_image.IMG_CloseAnimationEncoder(encoder::Ptr{IMG_AnimationEncoder})::Bool
end

const IMG_AnimationDecoderStatus = Int32
const IMG_DECODER_STATUS_INVALID = -1 % Int32
const IMG_DECODER_STATUS_OK = 0 % Int32
const IMG_DECODER_STATUS_FAILED = 1 % Int32
const IMG_DECODER_STATUS_COMPLETE = 2 % Int32

mutable struct IMG_AnimationDecoder end

function IMG_CreateAnimationDecoder(file)
    @ccall libsdl3_image.IMG_CreateAnimationDecoder(file::Ptr{Cchar})::Ptr{IMG_AnimationDecoder}
end

function IMG_CreateAnimationDecoder_IO(src, closeio, type)
    @ccall libsdl3_image.IMG_CreateAnimationDecoder_IO(src::Ptr{SDL_IOStream}, closeio::Bool, type::Ptr{Cchar})::Ptr{IMG_AnimationDecoder}
end

function IMG_CreateAnimationDecoderWithProperties(props)
    @ccall libsdl3_image.IMG_CreateAnimationDecoderWithProperties(props::SDL_PropertiesID)::Ptr{IMG_AnimationDecoder}
end

function IMG_GetAnimationDecoderProperties(decoder)
    @ccall libsdl3_image.IMG_GetAnimationDecoderProperties(decoder::Ptr{IMG_AnimationDecoder})::SDL_PropertiesID
end

function IMG_GetAnimationDecoderFrame(decoder, frame, duration)
    @ccall libsdl3_image.IMG_GetAnimationDecoderFrame(decoder::Ptr{IMG_AnimationDecoder}, frame::Ptr{Ptr{SDL_Surface}}, duration::Ptr{Uint64})::Bool
end

function IMG_GetAnimationDecoderStatus(decoder)
    @ccall libsdl3_image.IMG_GetAnimationDecoderStatus(decoder::Ptr{IMG_AnimationDecoder})::IMG_AnimationDecoderStatus
end

function IMG_ResetAnimationDecoder(decoder)
    @ccall libsdl3_image.IMG_ResetAnimationDecoder(decoder::Ptr{IMG_AnimationDecoder})::Bool
end

function IMG_CloseAnimationDecoder(decoder)
    @ccall libsdl3_image.IMG_CloseAnimationDecoder(decoder::Ptr{IMG_AnimationDecoder})::Bool
end

struct __JL_Ctag_2
    axis::Cint
    axis_min::Cint
    axis_max::Cint
end
function Base.getproperty(x::Ptr{__JL_Ctag_2}, f::Symbol)
    f === :axis && return Ptr{Cint}(x + 0)
    f === :axis_min && return Ptr{Cint}(x + 4)
    f === :axis_max && return Ptr{Cint}(x + 8)
    return getfield(x, f)
end

function Base.getproperty(x::__JL_Ctag_2, f::Symbol)
    r = Ref{__JL_Ctag_2}(x)
    ptr = Base.unsafe_convert(Ptr{__JL_Ctag_2}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{__JL_Ctag_2}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end


struct __JL_Ctag_3
    hat::Cint
    hat_mask::Cint
end
function Base.getproperty(x::Ptr{__JL_Ctag_3}, f::Symbol)
    f === :hat && return Ptr{Cint}(x + 0)
    f === :hat_mask && return Ptr{Cint}(x + 4)
    return getfield(x, f)
end

function Base.getproperty(x::__JL_Ctag_3, f::Symbol)
    r = Ref{__JL_Ctag_3}(x)
    ptr = Base.unsafe_convert(Ptr{__JL_Ctag_3}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{__JL_Ctag_3}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end


struct __JL_Ctag_5
    axis::SDL_GamepadAxis
    axis_min::Cint
    axis_max::Cint
end
function Base.getproperty(x::Ptr{__JL_Ctag_5}, f::Symbol)
    f === :axis && return Ptr{SDL_GamepadAxis}(x + 0)
    f === :axis_min && return Ptr{Cint}(x + 4)
    f === :axis_max && return Ptr{Cint}(x + 8)
    return getfield(x, f)
end

function Base.getproperty(x::__JL_Ctag_5, f::Symbol)
    r = Ref{__JL_Ctag_5}(x)
    ptr = Base.unsafe_convert(Ptr{__JL_Ctag_5}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{__JL_Ctag_5}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end


const SDL_PLATFORM_LINUX = 1

const SDL_PLATFORM_UNIX = 1

const SDL_ASSERT_LEVEL = 2

const SDL_NULL_WHILE_LOOP_CONDITION = 0

const SDL_AUDIO_MASK_BITSIZE = Cuint(0xff)

const SDL_AUDIO_MASK_FLOAT = Cuint(1) << 8

const SDL_AUDIO_MASK_BIG_ENDIAN = Cuint(1) << 12

const SDL_AUDIO_MASK_SIGNED = Cuint(1) << 15

const SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK = SDL_AudioDeviceID(Cuint(0xffffffff))

const SDL_AUDIO_DEVICE_DEFAULT_RECORDING = SDL_AudioDeviceID(Cuint(0xfffffffe))

const SDL_PROP_AUDIOSTREAM_AUTO_CLEANUP_BOOLEAN = "SDL.audiostream.auto_cleanup"

const SDL_BLENDMODE_NONE = Cuint(0x00000000)

const SDL_BLENDMODE_BLEND = Cuint(0x00000001)

const SDL_BLENDMODE_BLEND_PREMULTIPLIED = Cuint(0x00000010)

const SDL_BLENDMODE_ADD = Cuint(0x00000002)

const SDL_BLENDMODE_ADD_PREMULTIPLIED = Cuint(0x00000020)

const SDL_BLENDMODE_MOD = Cuint(0x00000004)

const SDL_BLENDMODE_MUL = Cuint(0x00000008)

const SDL_BLENDMODE_INVALID = Cuint(0x7fffffff)

const SDL_CACHELINE_SIZE = 128

const SDL_PROP_FILE_DIALOG_FILTERS_POINTER = "SDL.filedialog.filters"

const SDL_PROP_FILE_DIALOG_NFILTERS_NUMBER = "SDL.filedialog.nfilters"

const SDL_PROP_FILE_DIALOG_WINDOW_POINTER = "SDL.filedialog.window"

const SDL_PROP_FILE_DIALOG_LOCATION_STRING = "SDL.filedialog.location"

const SDL_PROP_FILE_DIALOG_MANY_BOOLEAN = "SDL.filedialog.many"

const SDL_PROP_FILE_DIALOG_TITLE_STRING = "SDL.filedialog.title"

const SDL_PROP_FILE_DIALOG_ACCEPT_STRING = "SDL.filedialog.accept"

const SDL_PROP_FILE_DIALOG_CANCEL_STRING = "SDL.filedialog.cancel"

const SDL_LIL_ENDIAN = 1234

const SDL_BIG_ENDIAN = 4321

const SDL_GLOB_CASEINSENSITIVE = Cuint(1) << 0

const SDL_PROP_JOYSTICK_CAP_MONO_LED_BOOLEAN = "SDL.joystick.cap.mono_led"

const SDL_PROP_GAMEPAD_CAP_MONO_LED_BOOLEAN = SDL_PROP_JOYSTICK_CAP_MONO_LED_BOOLEAN

const SDL_PROP_JOYSTICK_CAP_RGB_LED_BOOLEAN = "SDL.joystick.cap.rgb_led"

const SDL_PROP_GAMEPAD_CAP_RGB_LED_BOOLEAN = SDL_PROP_JOYSTICK_CAP_RGB_LED_BOOLEAN

const SDL_PROP_JOYSTICK_CAP_PLAYER_LED_BOOLEAN = "SDL.joystick.cap.player_led"

const SDL_PROP_GAMEPAD_CAP_PLAYER_LED_BOOLEAN = SDL_PROP_JOYSTICK_CAP_PLAYER_LED_BOOLEAN

const SDL_PROP_JOYSTICK_CAP_RUMBLE_BOOLEAN = "SDL.joystick.cap.rumble"

const SDL_PROP_GAMEPAD_CAP_RUMBLE_BOOLEAN = SDL_PROP_JOYSTICK_CAP_RUMBLE_BOOLEAN

const SDL_PROP_JOYSTICK_CAP_TRIGGER_RUMBLE_BOOLEAN = "SDL.joystick.cap.trigger_rumble"

const SDL_PROP_GAMEPAD_CAP_TRIGGER_RUMBLE_BOOLEAN = SDL_PROP_JOYSTICK_CAP_TRIGGER_RUMBLE_BOOLEAN

const SDL_GPU_TEXTUREUSAGE_SAMPLER = Cuint(1) << 0

const SDL_GPU_TEXTUREUSAGE_COLOR_TARGET = Cuint(1) << 1

const SDL_GPU_TEXTUREUSAGE_DEPTH_STENCIL_TARGET = Cuint(1) << 2

const SDL_GPU_TEXTUREUSAGE_GRAPHICS_STORAGE_READ = Cuint(1) << 3

const SDL_GPU_TEXTUREUSAGE_COMPUTE_STORAGE_READ = Cuint(1) << 4

const SDL_GPU_TEXTUREUSAGE_COMPUTE_STORAGE_WRITE = Cuint(1) << 5

const SDL_GPU_TEXTUREUSAGE_COMPUTE_STORAGE_SIMULTANEOUS_READ_WRITE = Cuint(1) << 6

const SDL_GPU_BUFFERUSAGE_VERTEX = Cuint(1) << 0

const SDL_GPU_BUFFERUSAGE_INDEX = Cuint(1) << 1

const SDL_GPU_BUFFERUSAGE_INDIRECT = Cuint(1) << 2

const SDL_GPU_BUFFERUSAGE_GRAPHICS_STORAGE_READ = Cuint(1) << 3

const SDL_GPU_BUFFERUSAGE_COMPUTE_STORAGE_READ = Cuint(1) << 4

const SDL_GPU_BUFFERUSAGE_COMPUTE_STORAGE_WRITE = Cuint(1) << 5

const SDL_GPU_SHADERFORMAT_INVALID = 0

const SDL_GPU_SHADERFORMAT_PRIVATE = Cuint(1) << 0

const SDL_GPU_SHADERFORMAT_SPIRV = Cuint(1) << 1

const SDL_GPU_SHADERFORMAT_DXBC = Cuint(1) << 2

const SDL_GPU_SHADERFORMAT_DXIL = Cuint(1) << 3

const SDL_GPU_SHADERFORMAT_MSL = Cuint(1) << 4

const SDL_GPU_SHADERFORMAT_METALLIB = Cuint(1) << 5

const SDL_GPU_COLORCOMPONENT_R = Cuint(1) << 0

const SDL_GPU_COLORCOMPONENT_G = Cuint(1) << 1

const SDL_GPU_COLORCOMPONENT_B = Cuint(1) << 2

const SDL_GPU_COLORCOMPONENT_A = Cuint(1) << 3

const SDL_PROP_GPU_DEVICE_CREATE_DEBUGMODE_BOOLEAN = "SDL.gpu.device.create.debugmode"

const SDL_PROP_GPU_DEVICE_CREATE_PREFERLOWPOWER_BOOLEAN = "SDL.gpu.device.create.preferlowpower"

const SDL_PROP_GPU_DEVICE_CREATE_VERBOSE_BOOLEAN = "SDL.gpu.device.create.verbose"

const SDL_PROP_GPU_DEVICE_CREATE_NAME_STRING = "SDL.gpu.device.create.name"

const SDL_PROP_GPU_DEVICE_CREATE_FEATURE_CLIP_DISTANCE_BOOLEAN = "SDL.gpu.device.create.feature.clip_distance"

const SDL_PROP_GPU_DEVICE_CREATE_FEATURE_DEPTH_CLAMPING_BOOLEAN = "SDL.gpu.device.create.feature.depth_clamping"

const SDL_PROP_GPU_DEVICE_CREATE_FEATURE_INDIRECT_DRAW_FIRST_INSTANCE_BOOLEAN = "SDL.gpu.device.create.feature.indirect_draw_first_instance"

const SDL_PROP_GPU_DEVICE_CREATE_FEATURE_ANISOTROPY_BOOLEAN = "SDL.gpu.device.create.feature.anisotropy"

const SDL_PROP_GPU_DEVICE_CREATE_SHADERS_PRIVATE_BOOLEAN = "SDL.gpu.device.create.shaders.private"

const SDL_PROP_GPU_DEVICE_CREATE_SHADERS_SPIRV_BOOLEAN = "SDL.gpu.device.create.shaders.spirv"

const SDL_PROP_GPU_DEVICE_CREATE_SHADERS_DXBC_BOOLEAN = "SDL.gpu.device.create.shaders.dxbc"

const SDL_PROP_GPU_DEVICE_CREATE_SHADERS_DXIL_BOOLEAN = "SDL.gpu.device.create.shaders.dxil"

const SDL_PROP_GPU_DEVICE_CREATE_SHADERS_MSL_BOOLEAN = "SDL.gpu.device.create.shaders.msl"

const SDL_PROP_GPU_DEVICE_CREATE_SHADERS_METALLIB_BOOLEAN = "SDL.gpu.device.create.shaders.metallib"

const SDL_PROP_GPU_DEVICE_CREATE_D3D12_ALLOW_FEWER_RESOURCE_SLOTS_BOOLEAN = "SDL.gpu.device.create.d3d12.allowtier1resourcebinding"

const SDL_PROP_GPU_DEVICE_CREATE_D3D12_SEMANTIC_NAME_STRING = "SDL.gpu.device.create.d3d12.semantic"

const SDL_PROP_GPU_DEVICE_CREATE_D3D12_AGILITY_SDK_VERSION_NUMBER = "SDL.gpu.device.create.d3d12.agility_sdk_version"

const SDL_PROP_GPU_DEVICE_CREATE_D3D12_AGILITY_SDK_PATH_STRING = "SDL.gpu.device.create.d3d12.agility_sdk_path"

const SDL_PROP_GPU_DEVICE_CREATE_VULKAN_REQUIRE_HARDWARE_ACCELERATION_BOOLEAN = "SDL.gpu.device.create.vulkan.requirehardwareacceleration"

const SDL_PROP_GPU_DEVICE_CREATE_VULKAN_OPTIONS_POINTER = "SDL.gpu.device.create.vulkan.options"

const SDL_PROP_GPU_DEVICE_CREATE_METAL_ALLOW_MACFAMILY1_BOOLEAN = "SDL.gpu.device.create.metal.allowmacfamily1"

const SDL_PROP_GPU_DEVICE_NAME_STRING = "SDL.gpu.device.name"

const SDL_PROP_GPU_DEVICE_DRIVER_NAME_STRING = "SDL.gpu.device.driver_name"

const SDL_PROP_GPU_DEVICE_DRIVER_VERSION_STRING = "SDL.gpu.device.driver_version"

const SDL_PROP_GPU_DEVICE_DRIVER_INFO_STRING = "SDL.gpu.device.driver_info"

const SDL_PROP_GPU_COMPUTEPIPELINE_CREATE_NAME_STRING = "SDL.gpu.computepipeline.create.name"

const SDL_PROP_GPU_GRAPHICSPIPELINE_CREATE_NAME_STRING = "SDL.gpu.graphicspipeline.create.name"

const SDL_PROP_GPU_SAMPLER_CREATE_NAME_STRING = "SDL.gpu.sampler.create.name"

const SDL_PROP_GPU_SHADER_CREATE_NAME_STRING = "SDL.gpu.shader.create.name"

const SDL_PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_R_FLOAT = "SDL.gpu.texture.create.d3d12.clear.r"

const SDL_PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_G_FLOAT = "SDL.gpu.texture.create.d3d12.clear.g"

const SDL_PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_B_FLOAT = "SDL.gpu.texture.create.d3d12.clear.b"

const SDL_PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_A_FLOAT = "SDL.gpu.texture.create.d3d12.clear.a"

const SDL_PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_DEPTH_FLOAT = "SDL.gpu.texture.create.d3d12.clear.depth"

const SDL_PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_STENCIL_NUMBER = "SDL.gpu.texture.create.d3d12.clear.stencil"

const SDL_PROP_GPU_TEXTURE_CREATE_NAME_STRING = "SDL.gpu.texture.create.name"

const SDL_PROP_GPU_BUFFER_CREATE_NAME_STRING = "SDL.gpu.buffer.create.name"

const SDL_PROP_GPU_TRANSFERBUFFER_CREATE_NAME_STRING = "SDL.gpu.transferbuffer.create.name"

const SDL_HAPTIC_INFINITY = Cuint(4294967295)

const SDL_HAPTIC_CONSTANT = Cuint(1) << 0

const SDL_HAPTIC_SINE = Cuint(1) << 1

const SDL_HAPTIC_SQUARE = Cuint(1) << 2

const SDL_HAPTIC_TRIANGLE = Cuint(1) << 3

const SDL_HAPTIC_SAWTOOTHUP = Cuint(1) << 4

const SDL_HAPTIC_SAWTOOTHDOWN = Cuint(1) << 5

const SDL_HAPTIC_RAMP = Cuint(1) << 6

const SDL_HAPTIC_SPRING = Cuint(1) << 7

const SDL_HAPTIC_DAMPER = Cuint(1) << 8

const SDL_HAPTIC_INERTIA = Cuint(1) << 9

const SDL_HAPTIC_FRICTION = Cuint(1) << 10

const SDL_HAPTIC_LEFTRIGHT = Cuint(1) << 11

const SDL_HAPTIC_RESERVED1 = Cuint(1) << 12

const SDL_HAPTIC_RESERVED2 = Cuint(1) << 13

const SDL_HAPTIC_RESERVED3 = Cuint(1) << 14

const SDL_HAPTIC_CUSTOM = Cuint(1) << 15

const SDL_HAPTIC_GAIN = Cuint(1) << 16

const SDL_HAPTIC_AUTOCENTER = Cuint(1) << 17

const SDL_HAPTIC_STATUS = Cuint(1) << 18

const SDL_HAPTIC_PAUSE = Cuint(1) << 19

const SDL_HAPTIC_POLAR = 0

const SDL_HAPTIC_CARTESIAN = 1

const SDL_HAPTIC_SPHERICAL = 2

const SDL_HAPTIC_STEERING_AXIS = 3

const SDL_PROP_HIDAPI_LIBUSB_DEVICE_HANDLE_POINTER = "SDL.hidapi.libusb.device.handle"

const SDL_HINT_ALLOW_ALT_TAB_WHILE_GRABBED = "SDL_ALLOW_ALT_TAB_WHILE_GRABBED"

const SDL_HINT_ANDROID_ALLOW_RECREATE_ACTIVITY = "SDL_ANDROID_ALLOW_RECREATE_ACTIVITY"

const SDL_HINT_ANDROID_BLOCK_ON_PAUSE = "SDL_ANDROID_BLOCK_ON_PAUSE"

const SDL_HINT_ANDROID_LOW_LATENCY_AUDIO = "SDL_ANDROID_LOW_LATENCY_AUDIO"

const SDL_HINT_ANDROID_AAUDIO_INPUT_PRESET = "SDL_ANDROID_AAUDIO_INPUT_PRESET"

const SDL_HINT_ANDROID_TRAP_BACK_BUTTON = "SDL_ANDROID_TRAP_BACK_BUTTON"

const SDL_HINT_APP_ID = "SDL_APP_ID"

const SDL_HINT_APP_NAME = "SDL_APP_NAME"

const SDL_HINT_APPLE_TV_CONTROLLER_UI_EVENTS = "SDL_APPLE_TV_CONTROLLER_UI_EVENTS"

const SDL_HINT_APPLE_TV_REMOTE_ALLOW_ROTATION = "SDL_APPLE_TV_REMOTE_ALLOW_ROTATION"

const SDL_HINT_AUDIO_ALSA_DEFAULT_DEVICE = "SDL_AUDIO_ALSA_DEFAULT_DEVICE"

const SDL_HINT_AUDIO_ALSA_DEFAULT_PLAYBACK_DEVICE = "SDL_AUDIO_ALSA_DEFAULT_PLAYBACK_DEVICE"

const SDL_HINT_AUDIO_ALSA_DEFAULT_RECORDING_DEVICE = "SDL_AUDIO_ALSA_DEFAULT_RECORDING_DEVICE"

const SDL_HINT_AUDIO_CATEGORY = "SDL_AUDIO_CATEGORY"

const SDL_HINT_AUDIO_CHANNELS = "SDL_AUDIO_CHANNELS"

const SDL_HINT_AUDIO_DEVICE_APP_ICON_NAME = "SDL_AUDIO_DEVICE_APP_ICON_NAME"

const SDL_HINT_AUDIO_DEVICE_SAMPLE_FRAMES = "SDL_AUDIO_DEVICE_SAMPLE_FRAMES"

const SDL_HINT_AUDIO_DEVICE_STREAM_NAME = "SDL_AUDIO_DEVICE_STREAM_NAME"

const SDL_HINT_AUDIO_DEVICE_STREAM_ROLE = "SDL_AUDIO_DEVICE_STREAM_ROLE"

const SDL_HINT_AUDIO_DEVICE_RAW_STREAM = "SDL_AUDIO_DEVICE_RAW_STREAM"

const SDL_HINT_AUDIO_DISK_INPUT_FILE = "SDL_AUDIO_DISK_INPUT_FILE"

const SDL_HINT_AUDIO_DISK_OUTPUT_FILE = "SDL_AUDIO_DISK_OUTPUT_FILE"

const SDL_HINT_AUDIO_DISK_TIMESCALE = "SDL_AUDIO_DISK_TIMESCALE"

const SDL_HINT_AUDIO_DRIVER = "SDL_AUDIO_DRIVER"

const SDL_HINT_AUDIO_DUMMY_TIMESCALE = "SDL_AUDIO_DUMMY_TIMESCALE"

const SDL_HINT_AUDIO_FORMAT = "SDL_AUDIO_FORMAT"

const SDL_HINT_AUDIO_FREQUENCY = "SDL_AUDIO_FREQUENCY"

const SDL_HINT_AUDIO_INCLUDE_MONITORS = "SDL_AUDIO_INCLUDE_MONITORS"

const SDL_HINT_AUTO_UPDATE_JOYSTICKS = "SDL_AUTO_UPDATE_JOYSTICKS"

const SDL_HINT_AUTO_UPDATE_SENSORS = "SDL_AUTO_UPDATE_SENSORS"

const SDL_HINT_BMP_SAVE_LEGACY_FORMAT = "SDL_BMP_SAVE_LEGACY_FORMAT"

const SDL_HINT_CAMERA_DRIVER = "SDL_CAMERA_DRIVER"

const SDL_HINT_CPU_FEATURE_MASK = "SDL_CPU_FEATURE_MASK"

const SDL_HINT_JOYSTICK_DIRECTINPUT = "SDL_JOYSTICK_DIRECTINPUT"

const SDL_HINT_FILE_DIALOG_DRIVER = "SDL_FILE_DIALOG_DRIVER"

const SDL_HINT_DISPLAY_USABLE_BOUNDS = "SDL_DISPLAY_USABLE_BOUNDS"

const SDL_HINT_INVALID_PARAM_CHECKS = "SDL_INVALID_PARAM_CHECKS"

const SDL_HINT_EMSCRIPTEN_ASYNCIFY = "SDL_EMSCRIPTEN_ASYNCIFY"

const SDL_HINT_EMSCRIPTEN_CANVAS_SELECTOR = "SDL_EMSCRIPTEN_CANVAS_SELECTOR"

const SDL_HINT_EMSCRIPTEN_KEYBOARD_ELEMENT = "SDL_EMSCRIPTEN_KEYBOARD_ELEMENT"

const SDL_HINT_ENABLE_SCREEN_KEYBOARD = "SDL_ENABLE_SCREEN_KEYBOARD"

const SDL_HINT_ENABLE_STEAM_SCREEN_KEYBOARD = "SDL_ENABLE_STEAM_SCREEN_KEYBOARD"

const SDL_HINT_EVDEV_DEVICES = "SDL_EVDEV_DEVICES"

const SDL_HINT_EVENT_LOGGING = "SDL_EVENT_LOGGING"

const SDL_HINT_FORCE_RAISEWINDOW = "SDL_FORCE_RAISEWINDOW"

const SDL_HINT_FRAMEBUFFER_ACCELERATION = "SDL_FRAMEBUFFER_ACCELERATION"

const SDL_HINT_GAMECONTROLLERCONFIG = "SDL_GAMECONTROLLERCONFIG"

const SDL_HINT_GAMECONTROLLERCONFIG_FILE = "SDL_GAMECONTROLLERCONFIG_FILE"

const SDL_HINT_GAMECONTROLLERTYPE = "SDL_GAMECONTROLLERTYPE"

const SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES = "SDL_GAMECONTROLLER_IGNORE_DEVICES"

const SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT = "SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT"

const SDL_HINT_GAMECONTROLLER_SENSOR_FUSION = "SDL_GAMECONTROLLER_SENSOR_FUSION"

const SDL_HINT_GDK_TEXTINPUT_DEFAULT_TEXT = "SDL_GDK_TEXTINPUT_DEFAULT_TEXT"

const SDL_HINT_GDK_TEXTINPUT_DESCRIPTION = "SDL_GDK_TEXTINPUT_DESCRIPTION"

const SDL_HINT_GDK_TEXTINPUT_MAX_LENGTH = "SDL_GDK_TEXTINPUT_MAX_LENGTH"

const SDL_HINT_GDK_TEXTINPUT_SCOPE = "SDL_GDK_TEXTINPUT_SCOPE"

const SDL_HINT_GDK_TEXTINPUT_TITLE = "SDL_GDK_TEXTINPUT_TITLE"

const SDL_HINT_HIDAPI_LIBUSB = "SDL_HIDAPI_LIBUSB"

const SDL_HINT_HIDAPI_LIBUSB_GAMECUBE = "SDL_HIDAPI_LIBUSB_GAMECUBE"

const SDL_HINT_HIDAPI_LIBUSB_WHITELIST = "SDL_HIDAPI_LIBUSB_WHITELIST"

const SDL_HINT_HIDAPI_UDEV = "SDL_HIDAPI_UDEV"

const SDL_HINT_GPU_DRIVER = "SDL_GPU_DRIVER"

const SDL_HINT_HIDAPI_ENUMERATE_ONLY_CONTROLLERS = "SDL_HIDAPI_ENUMERATE_ONLY_CONTROLLERS"

const SDL_HINT_HIDAPI_IGNORE_DEVICES = "SDL_HIDAPI_IGNORE_DEVICES"

const SDL_HINT_IME_IMPLEMENTED_UI = "SDL_IME_IMPLEMENTED_UI"

const SDL_HINT_IOS_HIDE_HOME_INDICATOR = "SDL_IOS_HIDE_HOME_INDICATOR"

const SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS = "SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS"

const SDL_HINT_JOYSTICK_ARCADESTICK_DEVICES = "SDL_JOYSTICK_ARCADESTICK_DEVICES"

const SDL_HINT_JOYSTICK_ARCADESTICK_DEVICES_EXCLUDED = "SDL_JOYSTICK_ARCADESTICK_DEVICES_EXCLUDED"

const SDL_HINT_JOYSTICK_BLACKLIST_DEVICES = "SDL_JOYSTICK_BLACKLIST_DEVICES"

const SDL_HINT_JOYSTICK_BLACKLIST_DEVICES_EXCLUDED = "SDL_JOYSTICK_BLACKLIST_DEVICES_EXCLUDED"

const SDL_HINT_JOYSTICK_DEVICE = "SDL_JOYSTICK_DEVICE"

const SDL_HINT_JOYSTICK_ENHANCED_REPORTS = "SDL_JOYSTICK_ENHANCED_REPORTS"

const SDL_HINT_JOYSTICK_FLIGHTSTICK_DEVICES = "SDL_JOYSTICK_FLIGHTSTICK_DEVICES"

const SDL_HINT_JOYSTICK_FLIGHTSTICK_DEVICES_EXCLUDED = "SDL_JOYSTICK_FLIGHTSTICK_DEVICES_EXCLUDED"

const SDL_HINT_JOYSTICK_GAMEINPUT = "SDL_JOYSTICK_GAMEINPUT"

const SDL_HINT_JOYSTICK_GAMEINPUT_RAW = "SDL_JOYSTICK_GAMEINPUT_RAW"

const SDL_HINT_JOYSTICK_GAMECUBE_DEVICES = "SDL_JOYSTICK_GAMECUBE_DEVICES"

const SDL_HINT_JOYSTICK_GAMECUBE_DEVICES_EXCLUDED = "SDL_JOYSTICK_GAMECUBE_DEVICES_EXCLUDED"

const SDL_HINT_JOYSTICK_HIDAPI = "SDL_JOYSTICK_HIDAPI"

const SDL_HINT_JOYSTICK_HIDAPI_COMBINE_JOY_CONS = "SDL_JOYSTICK_HIDAPI_COMBINE_JOY_CONS"

const SDL_HINT_JOYSTICK_HIDAPI_GAMECUBE = "SDL_JOYSTICK_HIDAPI_GAMECUBE"

const SDL_HINT_JOYSTICK_HIDAPI_GAMECUBE_RUMBLE_BRAKE = "SDL_JOYSTICK_HIDAPI_GAMECUBE_RUMBLE_BRAKE"

const SDL_HINT_JOYSTICK_HIDAPI_JOY_CONS = "SDL_JOYSTICK_HIDAPI_JOY_CONS"

const SDL_HINT_JOYSTICK_HIDAPI_JOYCON_HOME_LED = "SDL_JOYSTICK_HIDAPI_JOYCON_HOME_LED"

const SDL_HINT_JOYSTICK_HIDAPI_LUNA = "SDL_JOYSTICK_HIDAPI_LUNA"

const SDL_HINT_JOYSTICK_HIDAPI_NINTENDO_CLASSIC = "SDL_JOYSTICK_HIDAPI_NINTENDO_CLASSIC"

const SDL_HINT_JOYSTICK_HIDAPI_PS3 = "SDL_JOYSTICK_HIDAPI_PS3"

const SDL_HINT_JOYSTICK_HIDAPI_PS3_SIXAXIS_DRIVER = "SDL_JOYSTICK_HIDAPI_PS3_SIXAXIS_DRIVER"

const SDL_HINT_JOYSTICK_HIDAPI_PS4 = "SDL_JOYSTICK_HIDAPI_PS4"

const SDL_HINT_JOYSTICK_HIDAPI_PS4_REPORT_INTERVAL = "SDL_JOYSTICK_HIDAPI_PS4_REPORT_INTERVAL"

const SDL_HINT_JOYSTICK_HIDAPI_PS5 = "SDL_JOYSTICK_HIDAPI_PS5"

const SDL_HINT_JOYSTICK_HIDAPI_PS5_PLAYER_LED = "SDL_JOYSTICK_HIDAPI_PS5_PLAYER_LED"

const SDL_HINT_JOYSTICK_HIDAPI_SHIELD = "SDL_JOYSTICK_HIDAPI_SHIELD"

const SDL_HINT_JOYSTICK_HIDAPI_STADIA = "SDL_JOYSTICK_HIDAPI_STADIA"

const SDL_HINT_JOYSTICK_HIDAPI_STEAM = "SDL_JOYSTICK_HIDAPI_STEAM"

const SDL_HINT_JOYSTICK_HIDAPI_STEAM_HOME_LED = "SDL_JOYSTICK_HIDAPI_STEAM_HOME_LED"

const SDL_HINT_JOYSTICK_HIDAPI_STEAMDECK = "SDL_JOYSTICK_HIDAPI_STEAMDECK"

const SDL_HINT_JOYSTICK_HIDAPI_STEAM_HORI = "SDL_JOYSTICK_HIDAPI_STEAM_HORI"

const SDL_HINT_JOYSTICK_HIDAPI_LG4FF = "SDL_JOYSTICK_HIDAPI_LG4FF"

const SDL_HINT_JOYSTICK_HIDAPI_8BITDO = "SDL_JOYSTICK_HIDAPI_8BITDO"

const SDL_HINT_JOYSTICK_HIDAPI_SINPUT = "SDL_JOYSTICK_HIDAPI_SINPUT"

const SDL_HINT_JOYSTICK_HIDAPI_ZUIKI = "SDL_JOYSTICK_HIDAPI_ZUIKI"

const SDL_HINT_JOYSTICK_HIDAPI_FLYDIGI = "SDL_JOYSTICK_HIDAPI_FLYDIGI"

const SDL_HINT_JOYSTICK_HIDAPI_SWITCH = "SDL_JOYSTICK_HIDAPI_SWITCH"

const SDL_HINT_JOYSTICK_HIDAPI_SWITCH_HOME_LED = "SDL_JOYSTICK_HIDAPI_SWITCH_HOME_LED"

const SDL_HINT_JOYSTICK_HIDAPI_SWITCH_PLAYER_LED = "SDL_JOYSTICK_HIDAPI_SWITCH_PLAYER_LED"

const SDL_HINT_JOYSTICK_HIDAPI_SWITCH2 = "SDL_JOYSTICK_HIDAPI_SWITCH2"

const SDL_HINT_JOYSTICK_HIDAPI_VERTICAL_JOY_CONS = "SDL_JOYSTICK_HIDAPI_VERTICAL_JOY_CONS"

const SDL_HINT_JOYSTICK_HIDAPI_WII = "SDL_JOYSTICK_HIDAPI_WII"

const SDL_HINT_JOYSTICK_HIDAPI_WII_PLAYER_LED = "SDL_JOYSTICK_HIDAPI_WII_PLAYER_LED"

const SDL_HINT_JOYSTICK_HIDAPI_XBOX = "SDL_JOYSTICK_HIDAPI_XBOX"

const SDL_HINT_JOYSTICK_HIDAPI_XBOX_360 = "SDL_JOYSTICK_HIDAPI_XBOX_360"

const SDL_HINT_JOYSTICK_HIDAPI_XBOX_360_PLAYER_LED = "SDL_JOYSTICK_HIDAPI_XBOX_360_PLAYER_LED"

const SDL_HINT_JOYSTICK_HIDAPI_XBOX_360_WIRELESS = "SDL_JOYSTICK_HIDAPI_XBOX_360_WIRELESS"

const SDL_HINT_JOYSTICK_HIDAPI_XBOX_ONE = "SDL_JOYSTICK_HIDAPI_XBOX_ONE"

const SDL_HINT_JOYSTICK_HIDAPI_XBOX_ONE_HOME_LED = "SDL_JOYSTICK_HIDAPI_XBOX_ONE_HOME_LED"

const SDL_HINT_JOYSTICK_HIDAPI_GIP = "SDL_JOYSTICK_HIDAPI_GIP"

const SDL_HINT_JOYSTICK_HIDAPI_GIP_RESET_FOR_METADATA = "SDL_JOYSTICK_HIDAPI_GIP_RESET_FOR_METADATA"

const SDL_HINT_JOYSTICK_IOKIT = "SDL_JOYSTICK_IOKIT"

const SDL_HINT_JOYSTICK_LINUX_CLASSIC = "SDL_JOYSTICK_LINUX_CLASSIC"

const SDL_HINT_JOYSTICK_LINUX_DEADZONES = "SDL_JOYSTICK_LINUX_DEADZONES"

const SDL_HINT_JOYSTICK_LINUX_DIGITAL_HATS = "SDL_JOYSTICK_LINUX_DIGITAL_HATS"

const SDL_HINT_JOYSTICK_LINUX_HAT_DEADZONES = "SDL_JOYSTICK_LINUX_HAT_DEADZONES"

const SDL_HINT_JOYSTICK_MFI = "SDL_JOYSTICK_MFI"

const SDL_HINT_JOYSTICK_RAWINPUT = "SDL_JOYSTICK_RAWINPUT"

const SDL_HINT_JOYSTICK_RAWINPUT_CORRELATE_XINPUT = "SDL_JOYSTICK_RAWINPUT_CORRELATE_XINPUT"

const SDL_HINT_JOYSTICK_ROG_CHAKRAM = "SDL_JOYSTICK_ROG_CHAKRAM"

const SDL_HINT_JOYSTICK_THREAD = "SDL_JOYSTICK_THREAD"

const SDL_HINT_JOYSTICK_THROTTLE_DEVICES = "SDL_JOYSTICK_THROTTLE_DEVICES"

const SDL_HINT_JOYSTICK_THROTTLE_DEVICES_EXCLUDED = "SDL_JOYSTICK_THROTTLE_DEVICES_EXCLUDED"

const SDL_HINT_JOYSTICK_WGI = "SDL_JOYSTICK_WGI"

const SDL_HINT_JOYSTICK_WHEEL_DEVICES = "SDL_JOYSTICK_WHEEL_DEVICES"

const SDL_HINT_JOYSTICK_WHEEL_DEVICES_EXCLUDED = "SDL_JOYSTICK_WHEEL_DEVICES_EXCLUDED"

const SDL_HINT_JOYSTICK_ZERO_CENTERED_DEVICES = "SDL_JOYSTICK_ZERO_CENTERED_DEVICES"

const SDL_HINT_JOYSTICK_HAPTIC_AXES = "SDL_JOYSTICK_HAPTIC_AXES"

const SDL_HINT_KEYCODE_OPTIONS = "SDL_KEYCODE_OPTIONS"

const SDL_HINT_KMSDRM_DEVICE_INDEX = "SDL_KMSDRM_DEVICE_INDEX"

const SDL_HINT_KMSDRM_REQUIRE_DRM_MASTER = "SDL_KMSDRM_REQUIRE_DRM_MASTER"

const SDL_HINT_KMSDRM_ATOMIC = "SDL_KMSDRM_ATOMIC"

const SDL_HINT_LOGGING = "SDL_LOGGING"

const SDL_HINT_MAC_BACKGROUND_APP = "SDL_MAC_BACKGROUND_APP"

const SDL_HINT_MAC_CTRL_CLICK_EMULATE_RIGHT_CLICK = "SDL_MAC_CTRL_CLICK_EMULATE_RIGHT_CLICK"

const SDL_HINT_MAC_OPENGL_ASYNC_DISPATCH = "SDL_MAC_OPENGL_ASYNC_DISPATCH"

const SDL_HINT_MAC_OPTION_AS_ALT = "SDL_MAC_OPTION_AS_ALT"

const SDL_HINT_MAC_SCROLL_MOMENTUM = "SDL_MAC_SCROLL_MOMENTUM"

const SDL_HINT_MAC_PRESS_AND_HOLD = "SDL_MAC_PRESS_AND_HOLD"

const SDL_HINT_MAIN_CALLBACK_RATE = "SDL_MAIN_CALLBACK_RATE"

const SDL_HINT_MOUSE_AUTO_CAPTURE = "SDL_MOUSE_AUTO_CAPTURE"

const SDL_HINT_MOUSE_DOUBLE_CLICK_RADIUS = "SDL_MOUSE_DOUBLE_CLICK_RADIUS"

const SDL_HINT_MOUSE_DOUBLE_CLICK_TIME = "SDL_MOUSE_DOUBLE_CLICK_TIME"

const SDL_HINT_MOUSE_DEFAULT_SYSTEM_CURSOR = "SDL_MOUSE_DEFAULT_SYSTEM_CURSOR"

const SDL_HINT_MOUSE_DPI_SCALE_CURSORS = "SDL_MOUSE_DPI_SCALE_CURSORS"

const SDL_HINT_MOUSE_EMULATE_WARP_WITH_RELATIVE = "SDL_MOUSE_EMULATE_WARP_WITH_RELATIVE"

const SDL_HINT_MOUSE_FOCUS_CLICKTHROUGH = "SDL_MOUSE_FOCUS_CLICKTHROUGH"

const SDL_HINT_MOUSE_NORMAL_SPEED_SCALE = "SDL_MOUSE_NORMAL_SPEED_SCALE"

const SDL_HINT_MOUSE_RELATIVE_MODE_CENTER = "SDL_MOUSE_RELATIVE_MODE_CENTER"

const SDL_HINT_MOUSE_RELATIVE_SPEED_SCALE = "SDL_MOUSE_RELATIVE_SPEED_SCALE"

const SDL_HINT_MOUSE_RELATIVE_SYSTEM_SCALE = "SDL_MOUSE_RELATIVE_SYSTEM_SCALE"

const SDL_HINT_MOUSE_RELATIVE_WARP_MOTION = "SDL_MOUSE_RELATIVE_WARP_MOTION"

const SDL_HINT_MOUSE_RELATIVE_CURSOR_VISIBLE = "SDL_MOUSE_RELATIVE_CURSOR_VISIBLE"

const SDL_HINT_MOUSE_TOUCH_EVENTS = "SDL_MOUSE_TOUCH_EVENTS"

const SDL_HINT_MUTE_CONSOLE_KEYBOARD = "SDL_MUTE_CONSOLE_KEYBOARD"

const SDL_HINT_NO_SIGNAL_HANDLERS = "SDL_NO_SIGNAL_HANDLERS"

const SDL_HINT_OPENGL_LIBRARY = "SDL_OPENGL_LIBRARY"

const SDL_HINT_EGL_LIBRARY = "SDL_EGL_LIBRARY"

const SDL_HINT_OPENGL_ES_DRIVER = "SDL_OPENGL_ES_DRIVER"

const SDL_HINT_OPENGL_FORCE_SRGB_FRAMEBUFFER = "SDL_OPENGL_FORCE_SRGB_FRAMEBUFFER"

const SDL_HINT_OPENVR_LIBRARY = "SDL_OPENVR_LIBRARY"

const SDL_HINT_ORIENTATIONS = "SDL_ORIENTATIONS"

const SDL_HINT_POLL_SENTINEL = "SDL_POLL_SENTINEL"

const SDL_HINT_PREFERRED_LOCALES = "SDL_PREFERRED_LOCALES"

const SDL_HINT_QUIT_ON_LAST_WINDOW_CLOSE = "SDL_QUIT_ON_LAST_WINDOW_CLOSE"

const SDL_HINT_RENDER_DIRECT3D_THREADSAFE = "SDL_RENDER_DIRECT3D_THREADSAFE"

const SDL_HINT_RENDER_DIRECT3D11_DEBUG = "SDL_RENDER_DIRECT3D11_DEBUG"

const SDL_HINT_RENDER_DIRECT3D11_WARP = "SDL_RENDER_DIRECT3D11_WARP"

const SDL_HINT_RENDER_VULKAN_DEBUG = "SDL_RENDER_VULKAN_DEBUG"

const SDL_HINT_RENDER_GPU_DEBUG = "SDL_RENDER_GPU_DEBUG"

const SDL_HINT_RENDER_GPU_LOW_POWER = "SDL_RENDER_GPU_LOW_POWER"

const SDL_HINT_RENDER_DRIVER = "SDL_RENDER_DRIVER"

const SDL_HINT_RENDER_LINE_METHOD = "SDL_RENDER_LINE_METHOD"

const SDL_HINT_RENDER_METAL_PREFER_LOW_POWER_DEVICE = "SDL_RENDER_METAL_PREFER_LOW_POWER_DEVICE"

const SDL_HINT_RENDER_VSYNC = "SDL_RENDER_VSYNC"

const SDL_HINT_RETURN_KEY_HIDES_IME = "SDL_RETURN_KEY_HIDES_IME"

const SDL_HINT_ROG_GAMEPAD_MICE = "SDL_ROG_GAMEPAD_MICE"

const SDL_HINT_ROG_GAMEPAD_MICE_EXCLUDED = "SDL_ROG_GAMEPAD_MICE_EXCLUDED"

const SDL_HINT_PS2_GS_WIDTH = "SDL_PS2_GS_WIDTH"

const SDL_HINT_PS2_GS_HEIGHT = "SDL_PS2_GS_HEIGHT"

const SDL_HINT_PS2_GS_PROGRESSIVE = "SDL_PS2_GS_PROGRESSIVE"

const SDL_HINT_PS2_GS_MODE = "SDL_PS2_GS_MODE"

const SDL_HINT_PS2_GS_COLOR_DEPTH = "SDL_PS2_GS_COLOR_DEPTH"

const SDL_HINT_RPI_VIDEO_LAYER = "SDL_RPI_VIDEO_LAYER"

const SDL_HINT_SCREENSAVER_INHIBIT_ACTIVITY_NAME = "SDL_SCREENSAVER_INHIBIT_ACTIVITY_NAME"

const SDL_HINT_SHUTDOWN_DBUS_ON_QUIT = "SDL_SHUTDOWN_DBUS_ON_QUIT"

const SDL_HINT_STORAGE_TITLE_DRIVER = "SDL_STORAGE_TITLE_DRIVER"

const SDL_HINT_STORAGE_USER_DRIVER = "SDL_STORAGE_USER_DRIVER"

const SDL_HINT_THREAD_FORCE_REALTIME_TIME_CRITICAL = "SDL_THREAD_FORCE_REALTIME_TIME_CRITICAL"

const SDL_HINT_THREAD_PRIORITY_POLICY = "SDL_THREAD_PRIORITY_POLICY"

const SDL_HINT_TIMER_RESOLUTION = "SDL_TIMER_RESOLUTION"

const SDL_HINT_TOUCH_MOUSE_EVENTS = "SDL_TOUCH_MOUSE_EVENTS"

const SDL_HINT_TRACKPAD_IS_TOUCH_ONLY = "SDL_TRACKPAD_IS_TOUCH_ONLY"

const SDL_HINT_TV_REMOTE_AS_JOYSTICK = "SDL_TV_REMOTE_AS_JOYSTICK"

const SDL_HINT_VIDEO_ALLOW_SCREENSAVER = "SDL_VIDEO_ALLOW_SCREENSAVER"

const SDL_HINT_VIDEO_DISPLAY_PRIORITY = "SDL_VIDEO_DISPLAY_PRIORITY"

const SDL_HINT_VIDEO_DOUBLE_BUFFER = "SDL_VIDEO_DOUBLE_BUFFER"

const SDL_HINT_VIDEO_DRIVER = "SDL_VIDEO_DRIVER"

const SDL_HINT_VIDEO_DUMMY_SAVE_FRAMES = "SDL_VIDEO_DUMMY_SAVE_FRAMES"

const SDL_HINT_VIDEO_EGL_ALLOW_GETDISPLAY_FALLBACK = "SDL_VIDEO_EGL_ALLOW_GETDISPLAY_FALLBACK"

const SDL_HINT_VIDEO_FORCE_EGL = "SDL_VIDEO_FORCE_EGL"

const SDL_HINT_VIDEO_MAC_FULLSCREEN_SPACES = "SDL_VIDEO_MAC_FULLSCREEN_SPACES"

const SDL_HINT_VIDEO_MAC_FULLSCREEN_MENU_VISIBILITY = "SDL_VIDEO_MAC_FULLSCREEN_MENU_VISIBILITY"

const SDL_HINT_VIDEO_METAL_AUTO_RESIZE_DRAWABLE = "SDL_VIDEO_METAL_AUTO_RESIZE_DRAWABLE"

const SDL_HINT_VIDEO_MATCH_EXCLUSIVE_MODE_ON_MOVE = "SDL_VIDEO_MATCH_EXCLUSIVE_MODE_ON_MOVE"

const SDL_HINT_VIDEO_MINIMIZE_ON_FOCUS_LOSS = "SDL_VIDEO_MINIMIZE_ON_FOCUS_LOSS"

const SDL_HINT_VIDEO_OFFSCREEN_SAVE_FRAMES = "SDL_VIDEO_OFFSCREEN_SAVE_FRAMES"

const SDL_HINT_VIDEO_SYNC_WINDOW_OPERATIONS = "SDL_VIDEO_SYNC_WINDOW_OPERATIONS"

const SDL_HINT_VIDEO_WAYLAND_ALLOW_LIBDECOR = "SDL_VIDEO_WAYLAND_ALLOW_LIBDECOR"

const SDL_HINT_VIDEO_WAYLAND_MODE_EMULATION = "SDL_VIDEO_WAYLAND_MODE_EMULATION"

const SDL_HINT_VIDEO_WAYLAND_MODE_SCALING = "SDL_VIDEO_WAYLAND_MODE_SCALING"

const SDL_HINT_VIDEO_WAYLAND_PREFER_LIBDECOR = "SDL_VIDEO_WAYLAND_PREFER_LIBDECOR"

const SDL_HINT_VIDEO_WAYLAND_SCALE_TO_DISPLAY = "SDL_VIDEO_WAYLAND_SCALE_TO_DISPLAY"

const SDL_HINT_VIDEO_WIN_D3DCOMPILER = "SDL_VIDEO_WIN_D3DCOMPILER"

const SDL_HINT_VIDEO_X11_ENABLE_XSYNC_EXT = "SDL_VIDEO_X11_ENABLE_XSYNC_EXT"

const SDL_HINT_VIDEO_X11_EXTERNAL_WINDOW_INPUT = "SDL_VIDEO_X11_EXTERNAL_WINDOW_INPUT"

const SDL_HINT_VIDEO_X11_NET_WM_BYPASS_COMPOSITOR = "SDL_VIDEO_X11_NET_WM_BYPASS_COMPOSITOR"

const SDL_HINT_VIDEO_X11_NET_WM_PING = "SDL_VIDEO_X11_NET_WM_PING"

const SDL_HINT_VIDEO_X11_NODIRECTCOLOR = "SDL_VIDEO_X11_NODIRECTCOLOR"

const SDL_HINT_VIDEO_X11_SCALING_FACTOR = "SDL_VIDEO_X11_SCALING_FACTOR"

const SDL_HINT_VIDEO_X11_VISUALID = "SDL_VIDEO_X11_VISUALID"

const SDL_HINT_VIDEO_X11_WINDOW_VISUALID = "SDL_VIDEO_X11_WINDOW_VISUALID"

const SDL_HINT_VIDEO_X11_XRANDR = "SDL_VIDEO_X11_XRANDR"

const SDL_HINT_VITA_ENABLE_BACK_TOUCH = "SDL_VITA_ENABLE_BACK_TOUCH"

const SDL_HINT_VITA_ENABLE_FRONT_TOUCH = "SDL_VITA_ENABLE_FRONT_TOUCH"

const SDL_HINT_VITA_MODULE_PATH = "SDL_VITA_MODULE_PATH"

const SDL_HINT_VITA_PVR_INIT = "SDL_VITA_PVR_INIT"

const SDL_HINT_VITA_RESOLUTION = "SDL_VITA_RESOLUTION"

const SDL_HINT_VITA_PVR_OPENGL = "SDL_VITA_PVR_OPENGL"

const SDL_HINT_VITA_TOUCH_MOUSE_DEVICE = "SDL_VITA_TOUCH_MOUSE_DEVICE"

const SDL_HINT_VULKAN_DISPLAY = "SDL_VULKAN_DISPLAY"

const SDL_HINT_VULKAN_LIBRARY = "SDL_VULKAN_LIBRARY"

const SDL_HINT_WAVE_FACT_CHUNK = "SDL_WAVE_FACT_CHUNK"

const SDL_HINT_WAVE_CHUNK_LIMIT = "SDL_WAVE_CHUNK_LIMIT"

const SDL_HINT_WAVE_RIFF_CHUNK_SIZE = "SDL_WAVE_RIFF_CHUNK_SIZE"

const SDL_HINT_WAVE_TRUNCATION = "SDL_WAVE_TRUNCATION"

const SDL_HINT_WINDOW_ACTIVATE_WHEN_RAISED = "SDL_WINDOW_ACTIVATE_WHEN_RAISED"

const SDL_HINT_WINDOW_ACTIVATE_WHEN_SHOWN = "SDL_WINDOW_ACTIVATE_WHEN_SHOWN"

const SDL_HINT_WINDOW_ALLOW_TOPMOST = "SDL_WINDOW_ALLOW_TOPMOST"

const SDL_HINT_WINDOW_FRAME_USABLE_WHILE_CURSOR_HIDDEN = "SDL_WINDOW_FRAME_USABLE_WHILE_CURSOR_HIDDEN"

const SDL_HINT_WINDOWS_CLOSE_ON_ALT_F4 = "SDL_WINDOWS_CLOSE_ON_ALT_F4"

const SDL_HINT_WINDOWS_ENABLE_MENU_MNEMONICS = "SDL_WINDOWS_ENABLE_MENU_MNEMONICS"

const SDL_HINT_WINDOWS_ENABLE_MESSAGELOOP = "SDL_WINDOWS_ENABLE_MESSAGELOOP"

const SDL_HINT_WINDOWS_GAMEINPUT = "SDL_WINDOWS_GAMEINPUT"

const SDL_HINT_WINDOWS_RAW_KEYBOARD = "SDL_WINDOWS_RAW_KEYBOARD"

const SDL_HINT_WINDOWS_RAW_KEYBOARD_EXCLUDE_HOTKEYS = "SDL_WINDOWS_RAW_KEYBOARD_EXCLUDE_HOTKEYS"

const SDL_HINT_WINDOWS_RAW_KEYBOARD_INPUTSINK = "SDL_WINDOWS_RAW_KEYBOARD_INPUTSINK"

const SDL_HINT_WINDOWS_FORCE_SEMAPHORE_KERNEL = "SDL_WINDOWS_FORCE_SEMAPHORE_KERNEL"

const SDL_HINT_WINDOWS_INTRESOURCE_ICON = "SDL_WINDOWS_INTRESOURCE_ICON"

const SDL_HINT_WINDOWS_INTRESOURCE_ICON_SMALL = "SDL_WINDOWS_INTRESOURCE_ICON_SMALL"

const SDL_HINT_WINDOWS_USE_D3D9EX = "SDL_WINDOWS_USE_D3D9EX"

const SDL_HINT_WINDOWS_ERASE_BACKGROUND_MODE = "SDL_WINDOWS_ERASE_BACKGROUND_MODE"

const SDL_HINT_X11_FORCE_OVERRIDE_REDIRECT = "SDL_X11_FORCE_OVERRIDE_REDIRECT"

const SDL_HINT_X11_WINDOW_TYPE = "SDL_X11_WINDOW_TYPE"

const SDL_HINT_X11_XCB_LIBRARY = "SDL_X11_XCB_LIBRARY"

const SDL_HINT_XINPUT_ENABLED = "SDL_XINPUT_ENABLED"

const SDL_HINT_ASSERT = "SDL_ASSERT"

const SDL_HINT_PEN_MOUSE_EVENTS = "SDL_PEN_MOUSE_EVENTS"

const SDL_HINT_PEN_TOUCH_EVENTS = "SDL_PEN_TOUCH_EVENTS"

const SDL_INIT_AUDIO = Cuint(0x00000010)

const SDL_INIT_VIDEO = Cuint(0x00000020)

const SDL_INIT_JOYSTICK = Cuint(0x00000200)

const SDL_INIT_HAPTIC = Cuint(0x00001000)

const SDL_INIT_GAMEPAD = Cuint(0x00002000)

const SDL_INIT_EVENTS = Cuint(0x00004000)

const SDL_INIT_SENSOR = Cuint(0x00008000)

const SDL_INIT_CAMERA = Cuint(0x00010000)

const SDL_PROP_APP_METADATA_NAME_STRING = "SDL.app.metadata.name"

const SDL_PROP_APP_METADATA_VERSION_STRING = "SDL.app.metadata.version"

const SDL_PROP_APP_METADATA_IDENTIFIER_STRING = "SDL.app.metadata.identifier"

const SDL_PROP_APP_METADATA_CREATOR_STRING = "SDL.app.metadata.creator"

const SDL_PROP_APP_METADATA_COPYRIGHT_STRING = "SDL.app.metadata.copyright"

const SDL_PROP_APP_METADATA_URL_STRING = "SDL.app.metadata.url"

const SDL_PROP_APP_METADATA_TYPE_STRING = "SDL.app.metadata.type"

const SDL_PROP_IOSTREAM_WINDOWS_HANDLE_POINTER = "SDL.iostream.windows.handle"

const SDL_PROP_IOSTREAM_STDIO_FILE_POINTER = "SDL.iostream.stdio.file"

const SDL_PROP_IOSTREAM_FILE_DESCRIPTOR_NUMBER = "SDL.iostream.file_descriptor"

const SDL_PROP_IOSTREAM_ANDROID_AASSET_POINTER = "SDL.iostream.android.aasset"

const SDL_PROP_IOSTREAM_MEMORY_POINTER = "SDL.iostream.memory.base"

const SDL_PROP_IOSTREAM_MEMORY_SIZE_NUMBER = "SDL.iostream.memory.size"

const SDL_PROP_IOSTREAM_MEMORY_FREE_FUNC_POINTER = "SDL.iostream.memory.free"

const SDL_PROP_IOSTREAM_DYNAMIC_MEMORY_POINTER = "SDL.iostream.dynamic.memory"

const SDL_PROP_IOSTREAM_DYNAMIC_CHUNKSIZE_NUMBER = "SDL.iostream.dynamic.chunksize"

const SDL_JOYSTICK_AXIS_MAX = 32767

const SDL_JOYSTICK_AXIS_MIN = -32768

const SDL_HAT_CENTERED = Cuint(0x00)

const SDL_HAT_UP = Cuint(0x01)

const SDL_HAT_RIGHT = Cuint(0x02)

const SDL_HAT_DOWN = Cuint(0x04)

const SDL_HAT_LEFT = Cuint(0x08)

const SDL_HAT_RIGHTUP = SDL_HAT_RIGHT | SDL_HAT_UP

const SDL_HAT_RIGHTDOWN = SDL_HAT_RIGHT | SDL_HAT_DOWN

const SDL_HAT_LEFTUP = SDL_HAT_LEFT | SDL_HAT_UP

const SDL_HAT_LEFTDOWN = SDL_HAT_LEFT | SDL_HAT_DOWN

const SDL_PROP_TEXTINPUT_TYPE_NUMBER = "SDL.textinput.type"

const SDL_PROP_TEXTINPUT_CAPITALIZATION_NUMBER = "SDL.textinput.capitalization"

const SDL_PROP_TEXTINPUT_AUTOCORRECT_BOOLEAN = "SDL.textinput.autocorrect"

const SDL_PROP_TEXTINPUT_MULTILINE_BOOLEAN = "SDL.textinput.multiline"

const SDL_PROP_TEXTINPUT_ANDROID_INPUTTYPE_NUMBER = "SDL.textinput.android.inputtype"

const SDLK_EXTENDED_MASK = Cuint(1) << 29

const SDLK_SCANCODE_MASK = Cuint(1) << 30

const SDLK_UNKNOWN = Cuint(0x00000000)

const SDLK_RETURN = Cuint(0x0000000d)

const SDLK_ESCAPE = Cuint(0x0000001b)

const SDLK_BACKSPACE = Cuint(0x00000008)

const SDLK_TAB = Cuint(0x00000009)

const SDLK_SPACE = Cuint(0x00000020)

const SDLK_EXCLAIM = Cuint(0x00000021)

const SDLK_DBLAPOSTROPHE = Cuint(0x00000022)

const SDLK_HASH = Cuint(0x00000023)

const SDLK_DOLLAR = Cuint(0x00000024)

const SDLK_PERCENT = Cuint(0x00000025)

const SDLK_AMPERSAND = Cuint(0x00000026)

const SDLK_APOSTROPHE = Cuint(0x00000027)

const SDLK_LEFTPAREN = Cuint(0x00000028)

const SDLK_RIGHTPAREN = Cuint(0x00000029)

const SDLK_ASTERISK = Cuint(0x0000002a)

const SDLK_PLUS = Cuint(0x0000002b)

const SDLK_COMMA = Cuint(0x0000002c)

const SDLK_MINUS = Cuint(0x0000002d)

const SDLK_PERIOD = Cuint(0x0000002e)

const SDLK_SLASH = Cuint(0x0000002f)

const SDLK_0 = Cuint(0x00000030)

const SDLK_1 = Cuint(0x00000031)

const SDLK_2 = Cuint(0x00000032)

const SDLK_3 = Cuint(0x00000033)

const SDLK_4 = Cuint(0x00000034)

const SDLK_5 = Cuint(0x00000035)

const SDLK_6 = Cuint(0x00000036)

const SDLK_7 = Cuint(0x00000037)

const SDLK_8 = Cuint(0x00000038)

const SDLK_9 = Cuint(0x00000039)

const SDLK_COLON = Cuint(0x0000003a)

const SDLK_SEMICOLON = Cuint(0x0000003b)

const SDLK_LESS = Cuint(0x0000003c)

const SDLK_EQUALS = Cuint(0x0000003d)

const SDLK_GREATER = Cuint(0x0000003e)

const SDLK_QUESTION = Cuint(0x0000003f)

const SDLK_AT = Cuint(0x00000040)

const SDLK_LEFTBRACKET = Cuint(0x0000005b)

const SDLK_BACKSLASH = Cuint(0x0000005c)

const SDLK_RIGHTBRACKET = Cuint(0x0000005d)

const SDLK_CARET = Cuint(0x0000005e)

const SDLK_UNDERSCORE = Cuint(0x0000005f)

const SDLK_GRAVE = Cuint(0x00000060)

const SDLK_A = Cuint(0x00000061)

const SDLK_B = Cuint(0x00000062)

const SDLK_C = Cuint(0x00000063)

const SDLK_D = Cuint(0x00000064)

const SDLK_E = Cuint(0x00000065)

const SDLK_F = Cuint(0x00000066)

const SDLK_G = Cuint(0x00000067)

const SDLK_I = Cuint(0x00000069)

const SDLK_J = Cuint(0x0000006a)

const SDLK_K = Cuint(0x0000006b)

const SDLK_L = Cuint(0x0000006c)

const SDLK_M = Cuint(0x0000006d)

const SDLK_N = Cuint(0x0000006e)

const SDLK_O = Cuint(0x0000006f)

const SDLK_P = Cuint(0x00000070)

const SDLK_Q = Cuint(0x00000071)

const SDLK_R = Cuint(0x00000072)

const SDLK_S = Cuint(0x00000073)

const SDLK_T = Cuint(0x00000074)

const SDLK_U = Cuint(0x00000075)

const SDLK_V = Cuint(0x00000076)

const SDLK_W = Cuint(0x00000077)

const SDLK_X = Cuint(0x00000078)

const SDLK_Y = Cuint(0x00000079)

const SDLK_Z = Cuint(0x0000007a)

const SDLK_LEFTBRACE = Cuint(0x0000007b)

const SDLK_PIPE = Cuint(0x0000007c)

const SDLK_RIGHTBRACE = Cuint(0x0000007d)

const SDLK_TILDE = Cuint(0x0000007e)

const SDLK_DELETE = Cuint(0x0000007f)

const SDLK_PLUSMINUS = Cuint(0x000000b1)

const SDLK_CAPSLOCK = Cuint(0x40000039)

const SDLK_F1 = Cuint(0x4000003a)

const SDLK_F2 = Cuint(0x4000003b)

const SDLK_F3 = Cuint(0x4000003c)

const SDLK_F4 = Cuint(0x4000003d)

const SDLK_F5 = Cuint(0x4000003e)

const SDLK_F6 = Cuint(0x4000003f)

const SDLK_F7 = Cuint(0x40000040)

const SDLK_F8 = Cuint(0x40000041)

const SDLK_F9 = Cuint(0x40000042)

const SDLK_F10 = Cuint(0x40000043)

const SDLK_F11 = Cuint(0x40000044)

const SDLK_F12 = Cuint(0x40000045)

const SDLK_PRINTSCREEN = Cuint(0x40000046)

const SDLK_SCROLLLOCK = Cuint(0x40000047)

const SDLK_PAUSE = Cuint(0x40000048)

const SDLK_INSERT = Cuint(0x40000049)

const SDLK_HOME = Cuint(0x4000004a)

const SDLK_PAGEUP = Cuint(0x4000004b)

const SDLK_END = Cuint(0x4000004d)

const SDLK_PAGEDOWN = Cuint(0x4000004e)

const SDLK_RIGHT = Cuint(0x4000004f)

const SDLK_LEFT = Cuint(0x40000050)

const SDLK_DOWN = Cuint(0x40000051)

const SDLK_UP = Cuint(0x40000052)

const SDLK_NUMLOCKCLEAR = Cuint(0x40000053)

const SDLK_KP_DIVIDE = Cuint(0x40000054)

const SDLK_KP_MULTIPLY = Cuint(0x40000055)

const SDLK_KP_MINUS = Cuint(0x40000056)

const SDLK_KP_PLUS = Cuint(0x40000057)

const SDLK_KP_ENTER = Cuint(0x40000058)

const SDLK_KP_1 = Cuint(0x40000059)

const SDLK_KP_2 = Cuint(0x4000005a)

const SDLK_KP_3 = Cuint(0x4000005b)

const SDLK_KP_4 = Cuint(0x4000005c)

const SDLK_KP_5 = Cuint(0x4000005d)

const SDLK_KP_6 = Cuint(0x4000005e)

const SDLK_KP_7 = Cuint(0x4000005f)

const SDLK_KP_8 = Cuint(0x40000060)

const SDLK_KP_9 = Cuint(0x40000061)

const SDLK_KP_0 = Cuint(0x40000062)

const SDLK_KP_PERIOD = Cuint(0x40000063)

const SDLK_APPLICATION = Cuint(0x40000065)

const SDLK_POWER = Cuint(0x40000066)

const SDLK_KP_EQUALS = Cuint(0x40000067)

const SDLK_F13 = Cuint(0x40000068)

const SDLK_F14 = Cuint(0x40000069)

const SDLK_F15 = Cuint(0x4000006a)

const SDLK_F16 = Cuint(0x4000006b)

const SDLK_F17 = Cuint(0x4000006c)

const SDLK_F18 = Cuint(0x4000006d)

const SDLK_F19 = Cuint(0x4000006e)

const SDLK_F20 = Cuint(0x4000006f)

const SDLK_F21 = Cuint(0x40000070)

const SDLK_F22 = Cuint(0x40000071)

const SDLK_F23 = Cuint(0x40000072)

const SDLK_F24 = Cuint(0x40000073)

const SDLK_EXECUTE = Cuint(0x40000074)

const SDLK_HELP = Cuint(0x40000075)

const SDLK_MENU = Cuint(0x40000076)

const SDLK_SELECT = Cuint(0x40000077)

const SDLK_STOP = Cuint(0x40000078)

const SDLK_AGAIN = Cuint(0x40000079)

const SDLK_UNDO = Cuint(0x4000007a)

const SDLK_CUT = Cuint(0x4000007b)

const SDLK_COPY = Cuint(0x4000007c)

const SDLK_PASTE = Cuint(0x4000007d)

const SDLK_FIND = Cuint(0x4000007e)

const SDLK_MUTE = Cuint(0x4000007f)

const SDLK_VOLUMEUP = Cuint(0x40000080)

const SDLK_VOLUMEDOWN = Cuint(0x40000081)

const SDLK_KP_COMMA = Cuint(0x40000085)

const SDLK_KP_EQUALSAS400 = Cuint(0x40000086)

const SDLK_ALTERASE = Cuint(0x40000099)

const SDLK_SYSREQ = Cuint(0x4000009a)

const SDLK_CANCEL = Cuint(0x4000009b)

const SDLK_CLEAR = Cuint(0x4000009c)

const SDLK_PRIOR = Cuint(0x4000009d)

const SDLK_RETURN2 = Cuint(0x4000009e)

const SDLK_SEPARATOR = Cuint(0x4000009f)

const SDLK_OUT = Cuint(0x400000a0)

const SDLK_OPER = Cuint(0x400000a1)

const SDLK_CLEARAGAIN = Cuint(0x400000a2)

const SDLK_CRSEL = Cuint(0x400000a3)

const SDLK_EXSEL = Cuint(0x400000a4)

const SDLK_FRONT = Cuint(0x400000a5)

const SDLK_KP_00 = Cuint(0x400000b0)

const SDLK_KP_000 = Cuint(0x400000b1)

const SDLK_THOUSANDSSEPARATOR = Cuint(0x400000b2)

const SDLK_DECIMALSEPARATOR = Cuint(0x400000b3)

const SDLK_CURRENCYUNIT = Cuint(0x400000b4)

const SDLK_CURRENCYSUBUNIT = Cuint(0x400000b5)

const SDLK_KP_LEFTPAREN = Cuint(0x400000b6)

const SDLK_KP_RIGHTPAREN = Cuint(0x400000b7)

const SDLK_KP_LEFTBRACE = Cuint(0x400000b8)

const SDLK_KP_RIGHTBRACE = Cuint(0x400000b9)

const SDLK_KP_TAB = Cuint(0x400000ba)

const SDLK_KP_BACKSPACE = Cuint(0x400000bb)

const SDLK_KP_A = Cuint(0x400000bc)

const SDLK_KP_B = Cuint(0x400000bd)

const SDLK_KP_C = Cuint(0x400000be)

const SDLK_KP_D = Cuint(0x400000bf)

const SDLK_KP_E = Cuint(0x400000c0)

const SDLK_KP_F = Cuint(0x400000c1)

const SDLK_KP_XOR = Cuint(0x400000c2)

const SDLK_KP_POWER = Cuint(0x400000c3)

const SDLK_KP_PERCENT = Cuint(0x400000c4)

const SDLK_KP_LESS = Cuint(0x400000c5)

const SDLK_KP_GREATER = Cuint(0x400000c6)

const SDLK_KP_AMPERSAND = Cuint(0x400000c7)

const SDLK_KP_DBLAMPERSAND = Cuint(0x400000c8)

const SDLK_KP_VERTICALBAR = Cuint(0x400000c9)

const SDLK_KP_DBLVERTICALBAR = Cuint(0x400000ca)

const SDLK_KP_COLON = Cuint(0x400000cb)

const SDLK_KP_HASH = Cuint(0x400000cc)

const SDLK_KP_SPACE = Cuint(0x400000cd)

const SDLK_KP_AT = Cuint(0x400000ce)

const SDLK_KP_EXCLAM = Cuint(0x400000cf)

const SDLK_KP_MEMSTORE = Cuint(0x400000d0)

const SDLK_KP_MEMRECALL = Cuint(0x400000d1)

const SDLK_KP_MEMCLEAR = Cuint(0x400000d2)

const SDLK_KP_MEMADD = Cuint(0x400000d3)

const SDLK_KP_MEMSUBTRACT = Cuint(0x400000d4)

const SDLK_KP_MEMMULTIPLY = Cuint(0x400000d5)

const SDLK_KP_MEMDIVIDE = Cuint(0x400000d6)

const SDLK_KP_PLUSMINUS = Cuint(0x400000d7)

const SDLK_KP_CLEAR = Cuint(0x400000d8)

const SDLK_KP_CLEARENTRY = Cuint(0x400000d9)

const SDLK_KP_BINARY = Cuint(0x400000da)

const SDLK_KP_OCTAL = Cuint(0x400000db)

const SDLK_KP_DECIMAL = Cuint(0x400000dc)

const SDLK_KP_HEXADECIMAL = Cuint(0x400000dd)

const SDLK_LCTRL = Cuint(0x400000e0)

const SDLK_LSHIFT = Cuint(0x400000e1)

const SDLK_LALT = Cuint(0x400000e2)

const SDLK_LGUI = Cuint(0x400000e3)

const SDLK_RCTRL = Cuint(0x400000e4)

const SDLK_RSHIFT = Cuint(0x400000e5)

const SDLK_RALT = Cuint(0x400000e6)

const SDLK_RGUI = Cuint(0x400000e7)

const SDLK_MODE = Cuint(0x40000101)

const SDLK_SLEEP = Cuint(0x40000102)

const SDLK_WAKE = Cuint(0x40000103)

const SDLK_CHANNEL_INCREMENT = Cuint(0x40000104)

const SDLK_CHANNEL_DECREMENT = Cuint(0x40000105)

const SDLK_MEDIA_PLAY = Cuint(0x40000106)

const SDLK_MEDIA_PAUSE = Cuint(0x40000107)

const SDLK_MEDIA_RECORD = Cuint(0x40000108)

const SDLK_MEDIA_FAST_FORWARD = Cuint(0x40000109)

const SDLK_MEDIA_REWIND = Cuint(0x4000010a)

const SDLK_MEDIA_NEXT_TRACK = Cuint(0x4000010b)

const SDLK_MEDIA_PREVIOUS_TRACK = Cuint(0x4000010c)

const SDLK_MEDIA_STOP = Cuint(0x4000010d)

const SDLK_MEDIA_EJECT = Cuint(0x4000010e)

const SDLK_MEDIA_PLAY_PAUSE = Cuint(0x4000010f)

const SDLK_MEDIA_SELECT = Cuint(0x40000110)

const SDLK_AC_NEW = Cuint(0x40000111)

const SDLK_AC_OPEN = Cuint(0x40000112)

const SDLK_AC_CLOSE = Cuint(0x40000113)

const SDLK_AC_EXIT = Cuint(0x40000114)

const SDLK_AC_SAVE = Cuint(0x40000115)

const SDLK_AC_PRINT = Cuint(0x40000116)

const SDLK_AC_PROPERTIES = Cuint(0x40000117)

const SDLK_AC_SEARCH = Cuint(0x40000118)

const SDLK_AC_HOME = Cuint(0x40000119)

const SDLK_AC_BACK = Cuint(0x4000011a)

const SDLK_AC_FORWARD = Cuint(0x4000011b)

const SDLK_AC_STOP = Cuint(0x4000011c)

const SDLK_AC_REFRESH = Cuint(0x4000011d)

const SDLK_AC_BOOKMARKS = Cuint(0x4000011e)

const SDLK_SOFTLEFT = Cuint(0x4000011f)

const SDLK_SOFTRIGHT = Cuint(0x40000120)

const SDLK_CALL = Cuint(0x40000121)

const SDLK_ENDCALL = Cuint(0x40000122)

const SDLK_LEFT_TAB = Cuint(0x20000001)

const SDLK_LEVEL5_SHIFT = Cuint(0x20000002)

const SDLK_MULTI_KEY_COMPOSE = Cuint(0x20000003)

const SDLK_LMETA = Cuint(0x20000004)

const SDLK_RMETA = Cuint(0x20000005)

const SDLK_LHYPER = Cuint(0x20000006)

const SDLK_RHYPER = Cuint(0x20000007)

const SDL_KMOD_NONE = Cuint(0x0000)

const SDL_KMOD_LSHIFT = Cuint(0x0001)

const SDL_KMOD_RSHIFT = Cuint(0x0002)

const SDL_KMOD_LEVEL5 = Cuint(0x0004)

const SDL_KMOD_LCTRL = Cuint(0x0040)

const SDL_KMOD_RCTRL = Cuint(0x0080)

const SDL_KMOD_LALT = Cuint(0x0100)

const SDL_KMOD_RALT = Cuint(0x0200)

const SDL_KMOD_LGUI = Cuint(0x0400)

const SDL_KMOD_RGUI = Cuint(0x0800)

const SDL_KMOD_NUM = Cuint(0x1000)

const SDL_KMOD_CAPS = Cuint(0x2000)

const SDL_KMOD_MODE = Cuint(0x4000)

const SDL_KMOD_SCROLL = Cuint(0x8000)

const SDL_KMOD_CTRL = SDL_KMOD_LCTRL | SDL_KMOD_RCTRL

const SDL_KMOD_SHIFT = SDL_KMOD_LSHIFT | SDL_KMOD_RSHIFT

const SDL_KMOD_ALT = SDL_KMOD_LALT | SDL_KMOD_RALT

const SDL_KMOD_GUI = SDL_KMOD_LGUI | SDL_KMOD_RGUI

const SDL_MESSAGEBOX_ERROR = Cuint(0x00000010)

const SDL_MESSAGEBOX_WARNING = Cuint(0x00000020)

const SDL_MESSAGEBOX_INFORMATION = Cuint(0x00000040)

const SDL_MESSAGEBOX_BUTTONS_LEFT_TO_RIGHT = Cuint(0x00000080)

const SDL_MESSAGEBOX_BUTTONS_RIGHT_TO_LEFT = Cuint(0x00000100)

const SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT = Cuint(0x00000001)

const SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT = Cuint(0x00000002)

const SDL_BUTTON_LEFT = 1

const SDL_BUTTON_MIDDLE = 2

const SDL_BUTTON_RIGHT = 3

const SDL_BUTTON_X1 = 4

const SDL_BUTTON_X2 = 5

const SDL_BUTTON_LMASK = SDL_BUTTON_MASK(SDL_BUTTON_LEFT)

const SDL_BUTTON_MMASK = SDL_BUTTON_MASK(SDL_BUTTON_MIDDLE)

const SDL_BUTTON_RMASK = SDL_BUTTON_MASK(SDL_BUTTON_RIGHT)

const SDL_BUTTON_X1MASK = SDL_BUTTON_MASK(SDL_BUTTON_X1)

const SDL_BUTTON_X2MASK = SDL_BUTTON_MASK(SDL_BUTTON_X2)

const SDL_PEN_INPUT_DOWN = Cuint(1) << 0

const SDL_PEN_INPUT_BUTTON_1 = Cuint(1) << 1

const SDL_PEN_INPUT_BUTTON_2 = Cuint(1) << 2

const SDL_PEN_INPUT_BUTTON_3 = Cuint(1) << 3

const SDL_PEN_INPUT_BUTTON_4 = Cuint(1) << 4

const SDL_PEN_INPUT_BUTTON_5 = Cuint(1) << 5

const SDL_PEN_INPUT_ERASER_TIP = Cuint(1) << 30

const SDL_PEN_INPUT_IN_PROXIMITY = Cuint(1) << 31

const SDL_ALPHA_OPAQUE = 255

const SDL_ALPHA_OPAQUE_FLOAT = Float32(1.0)

const SDL_ALPHA_TRANSPARENT = 0

const SDL_ALPHA_TRANSPARENT_FLOAT = Float32(0.0)

const SDL_PROP_PROCESS_CREATE_ARGS_POINTER = "SDL.process.create.args"

const SDL_PROP_PROCESS_CREATE_ENVIRONMENT_POINTER = "SDL.process.create.environment"

const SDL_PROP_PROCESS_CREATE_WORKING_DIRECTORY_STRING = "SDL.process.create.working_directory"

const SDL_PROP_PROCESS_CREATE_STDIN_NUMBER = "SDL.process.create.stdin_option"

const SDL_PROP_PROCESS_CREATE_STDIN_POINTER = "SDL.process.create.stdin_source"

const SDL_PROP_PROCESS_CREATE_STDOUT_NUMBER = "SDL.process.create.stdout_option"

const SDL_PROP_PROCESS_CREATE_STDOUT_POINTER = "SDL.process.create.stdout_source"

const SDL_PROP_PROCESS_CREATE_STDERR_NUMBER = "SDL.process.create.stderr_option"

const SDL_PROP_PROCESS_CREATE_STDERR_POINTER = "SDL.process.create.stderr_source"

const SDL_PROP_PROCESS_CREATE_STDERR_TO_STDOUT_BOOLEAN = "SDL.process.create.stderr_to_stdout"

const SDL_PROP_PROCESS_CREATE_BACKGROUND_BOOLEAN = "SDL.process.create.background"

const SDL_PROP_PROCESS_CREATE_CMDLINE_STRING = "SDL.process.create.cmdline"

const SDL_PROP_PROCESS_PID_NUMBER = "SDL.process.pid"

const SDL_PROP_PROCESS_STDIN_POINTER = "SDL.process.stdin"

const SDL_PROP_PROCESS_STDOUT_POINTER = "SDL.process.stdout"

const SDL_PROP_PROCESS_STDERR_POINTER = "SDL.process.stderr"

const SDL_PROP_PROCESS_BACKGROUND_BOOLEAN = "SDL.process.background"

const SDL_PROP_NAME_STRING = "SDL.name"

const SDL_SOFTWARE_RENDERER = "software"

const SDL_GPU_RENDERER = "gpu"

const SDL_PROP_RENDERER_CREATE_NAME_STRING = "SDL.renderer.create.name"

const SDL_PROP_RENDERER_CREATE_WINDOW_POINTER = "SDL.renderer.create.window"

const SDL_PROP_RENDERER_CREATE_SURFACE_POINTER = "SDL.renderer.create.surface"

const SDL_PROP_RENDERER_CREATE_OUTPUT_COLORSPACE_NUMBER = "SDL.renderer.create.output_colorspace"

const SDL_PROP_RENDERER_CREATE_PRESENT_VSYNC_NUMBER = "SDL.renderer.create.present_vsync"

const SDL_PROP_RENDERER_CREATE_GPU_DEVICE_POINTER = "SDL.renderer.create.gpu.device"

const SDL_PROP_RENDERER_CREATE_GPU_SHADERS_SPIRV_BOOLEAN = "SDL.renderer.create.gpu.shaders_spirv"

const SDL_PROP_RENDERER_CREATE_GPU_SHADERS_DXIL_BOOLEAN = "SDL.renderer.create.gpu.shaders_dxil"

const SDL_PROP_RENDERER_CREATE_GPU_SHADERS_MSL_BOOLEAN = "SDL.renderer.create.gpu.shaders_msl"

const SDL_PROP_RENDERER_CREATE_VULKAN_INSTANCE_POINTER = "SDL.renderer.create.vulkan.instance"

const SDL_PROP_RENDERER_CREATE_VULKAN_SURFACE_NUMBER = "SDL.renderer.create.vulkan.surface"

const SDL_PROP_RENDERER_CREATE_VULKAN_PHYSICAL_DEVICE_POINTER = "SDL.renderer.create.vulkan.physical_device"

const SDL_PROP_RENDERER_CREATE_VULKAN_DEVICE_POINTER = "SDL.renderer.create.vulkan.device"

const SDL_PROP_RENDERER_CREATE_VULKAN_GRAPHICS_QUEUE_FAMILY_INDEX_NUMBER = "SDL.renderer.create.vulkan.graphics_queue_family_index"

const SDL_PROP_RENDERER_CREATE_VULKAN_PRESENT_QUEUE_FAMILY_INDEX_NUMBER = "SDL.renderer.create.vulkan.present_queue_family_index"

const SDL_PROP_RENDERER_NAME_STRING = "SDL.renderer.name"

const SDL_PROP_RENDERER_WINDOW_POINTER = "SDL.renderer.window"

const SDL_PROP_RENDERER_SURFACE_POINTER = "SDL.renderer.surface"

const SDL_PROP_RENDERER_VSYNC_NUMBER = "SDL.renderer.vsync"

const SDL_PROP_RENDERER_MAX_TEXTURE_SIZE_NUMBER = "SDL.renderer.max_texture_size"

const SDL_PROP_RENDERER_TEXTURE_FORMATS_POINTER = "SDL.renderer.texture_formats"

const SDL_PROP_RENDERER_TEXTURE_WRAPPING_BOOLEAN = "SDL.renderer.texture_wrapping"

const SDL_PROP_RENDERER_OUTPUT_COLORSPACE_NUMBER = "SDL.renderer.output_colorspace"

const SDL_PROP_RENDERER_HDR_ENABLED_BOOLEAN = "SDL.renderer.HDR_enabled"

const SDL_PROP_RENDERER_SDR_WHITE_POINT_FLOAT = "SDL.renderer.SDR_white_point"

const SDL_PROP_RENDERER_HDR_HEADROOM_FLOAT = "SDL.renderer.HDR_headroom"

const SDL_PROP_RENDERER_D3D9_DEVICE_POINTER = "SDL.renderer.d3d9.device"

const SDL_PROP_RENDERER_D3D11_DEVICE_POINTER = "SDL.renderer.d3d11.device"

const SDL_PROP_RENDERER_D3D11_SWAPCHAIN_POINTER = "SDL.renderer.d3d11.swap_chain"

const SDL_PROP_RENDERER_D3D12_DEVICE_POINTER = "SDL.renderer.d3d12.device"

const SDL_PROP_RENDERER_D3D12_SWAPCHAIN_POINTER = "SDL.renderer.d3d12.swap_chain"

const SDL_PROP_RENDERER_D3D12_COMMAND_QUEUE_POINTER = "SDL.renderer.d3d12.command_queue"

const SDL_PROP_RENDERER_VULKAN_INSTANCE_POINTER = "SDL.renderer.vulkan.instance"

const SDL_PROP_RENDERER_VULKAN_SURFACE_NUMBER = "SDL.renderer.vulkan.surface"

const SDL_PROP_RENDERER_VULKAN_PHYSICAL_DEVICE_POINTER = "SDL.renderer.vulkan.physical_device"

const SDL_PROP_RENDERER_VULKAN_DEVICE_POINTER = "SDL.renderer.vulkan.device"

const SDL_PROP_RENDERER_VULKAN_GRAPHICS_QUEUE_FAMILY_INDEX_NUMBER = "SDL.renderer.vulkan.graphics_queue_family_index"

const SDL_PROP_RENDERER_VULKAN_PRESENT_QUEUE_FAMILY_INDEX_NUMBER = "SDL.renderer.vulkan.present_queue_family_index"

const SDL_PROP_RENDERER_VULKAN_SWAPCHAIN_IMAGE_COUNT_NUMBER = "SDL.renderer.vulkan.swapchain_image_count"

const SDL_PROP_RENDERER_GPU_DEVICE_POINTER = "SDL.renderer.gpu.device"

const SDL_PROP_TEXTURE_CREATE_COLORSPACE_NUMBER = "SDL.texture.create.colorspace"

const SDL_PROP_TEXTURE_CREATE_FORMAT_NUMBER = "SDL.texture.create.format"

const SDL_PROP_TEXTURE_CREATE_ACCESS_NUMBER = "SDL.texture.create.access"

const SDL_PROP_TEXTURE_CREATE_WIDTH_NUMBER = "SDL.texture.create.width"

const SDL_PROP_TEXTURE_CREATE_HEIGHT_NUMBER = "SDL.texture.create.height"

const SDL_PROP_TEXTURE_CREATE_PALETTE_POINTER = "SDL.texture.create.palette"

const SDL_PROP_TEXTURE_CREATE_SDR_WHITE_POINT_FLOAT = "SDL.texture.create.SDR_white_point"

const SDL_PROP_TEXTURE_CREATE_HDR_HEADROOM_FLOAT = "SDL.texture.create.HDR_headroom"

const SDL_PROP_TEXTURE_CREATE_D3D11_TEXTURE_POINTER = "SDL.texture.create.d3d11.texture"

const SDL_PROP_TEXTURE_CREATE_D3D11_TEXTURE_U_POINTER = "SDL.texture.create.d3d11.texture_u"

const SDL_PROP_TEXTURE_CREATE_D3D11_TEXTURE_V_POINTER = "SDL.texture.create.d3d11.texture_v"

const SDL_PROP_TEXTURE_CREATE_D3D12_TEXTURE_POINTER = "SDL.texture.create.d3d12.texture"

const SDL_PROP_TEXTURE_CREATE_D3D12_TEXTURE_U_POINTER = "SDL.texture.create.d3d12.texture_u"

const SDL_PROP_TEXTURE_CREATE_D3D12_TEXTURE_V_POINTER = "SDL.texture.create.d3d12.texture_v"

const SDL_PROP_TEXTURE_CREATE_METAL_PIXELBUFFER_POINTER = "SDL.texture.create.metal.pixelbuffer"

const SDL_PROP_TEXTURE_CREATE_OPENGL_TEXTURE_NUMBER = "SDL.texture.create.opengl.texture"

const SDL_PROP_TEXTURE_CREATE_OPENGL_TEXTURE_UV_NUMBER = "SDL.texture.create.opengl.texture_uv"

const SDL_PROP_TEXTURE_CREATE_OPENGL_TEXTURE_U_NUMBER = "SDL.texture.create.opengl.texture_u"

const SDL_PROP_TEXTURE_CREATE_OPENGL_TEXTURE_V_NUMBER = "SDL.texture.create.opengl.texture_v"

const SDL_PROP_TEXTURE_CREATE_OPENGLES2_TEXTURE_NUMBER = "SDL.texture.create.opengles2.texture"

const SDL_PROP_TEXTURE_CREATE_OPENGLES2_TEXTURE_UV_NUMBER = "SDL.texture.create.opengles2.texture_uv"

const SDL_PROP_TEXTURE_CREATE_OPENGLES2_TEXTURE_U_NUMBER = "SDL.texture.create.opengles2.texture_u"

const SDL_PROP_TEXTURE_CREATE_OPENGLES2_TEXTURE_V_NUMBER = "SDL.texture.create.opengles2.texture_v"

const SDL_PROP_TEXTURE_CREATE_VULKAN_TEXTURE_NUMBER = "SDL.texture.create.vulkan.texture"

const SDL_PROP_TEXTURE_CREATE_VULKAN_LAYOUT_NUMBER = "SDL.texture.create.vulkan.layout"

const SDL_PROP_TEXTURE_CREATE_GPU_TEXTURE_POINTER = "SDL.texture.create.gpu.texture"

const SDL_PROP_TEXTURE_CREATE_GPU_TEXTURE_UV_POINTER = "SDL.texture.create.gpu.texture_uv"

const SDL_PROP_TEXTURE_CREATE_GPU_TEXTURE_U_POINTER = "SDL.texture.create.gpu.texture_u"

const SDL_PROP_TEXTURE_CREATE_GPU_TEXTURE_V_POINTER = "SDL.texture.create.gpu.texture_v"

const SDL_PROP_TEXTURE_COLORSPACE_NUMBER = "SDL.texture.colorspace"

const SDL_PROP_TEXTURE_FORMAT_NUMBER = "SDL.texture.format"

const SDL_PROP_TEXTURE_ACCESS_NUMBER = "SDL.texture.access"

const SDL_PROP_TEXTURE_WIDTH_NUMBER = "SDL.texture.width"

const SDL_PROP_TEXTURE_HEIGHT_NUMBER = "SDL.texture.height"

const SDL_PROP_TEXTURE_SDR_WHITE_POINT_FLOAT = "SDL.texture.SDR_white_point"

const SDL_PROP_TEXTURE_HDR_HEADROOM_FLOAT = "SDL.texture.HDR_headroom"

const SDL_PROP_TEXTURE_D3D11_TEXTURE_POINTER = "SDL.texture.d3d11.texture"

const SDL_PROP_TEXTURE_D3D11_TEXTURE_U_POINTER = "SDL.texture.d3d11.texture_u"

const SDL_PROP_TEXTURE_D3D11_TEXTURE_V_POINTER = "SDL.texture.d3d11.texture_v"

const SDL_PROP_TEXTURE_D3D12_TEXTURE_POINTER = "SDL.texture.d3d12.texture"

const SDL_PROP_TEXTURE_D3D12_TEXTURE_U_POINTER = "SDL.texture.d3d12.texture_u"

const SDL_PROP_TEXTURE_D3D12_TEXTURE_V_POINTER = "SDL.texture.d3d12.texture_v"

const SDL_PROP_TEXTURE_OPENGL_TEXTURE_NUMBER = "SDL.texture.opengl.texture"

const SDL_PROP_TEXTURE_OPENGL_TEXTURE_UV_NUMBER = "SDL.texture.opengl.texture_uv"

const SDL_PROP_TEXTURE_OPENGL_TEXTURE_U_NUMBER = "SDL.texture.opengl.texture_u"

const SDL_PROP_TEXTURE_OPENGL_TEXTURE_V_NUMBER = "SDL.texture.opengl.texture_v"

const SDL_PROP_TEXTURE_OPENGL_TEXTURE_TARGET_NUMBER = "SDL.texture.opengl.target"

const SDL_PROP_TEXTURE_OPENGL_TEX_W_FLOAT = "SDL.texture.opengl.tex_w"

const SDL_PROP_TEXTURE_OPENGL_TEX_H_FLOAT = "SDL.texture.opengl.tex_h"

const SDL_PROP_TEXTURE_OPENGLES2_TEXTURE_NUMBER = "SDL.texture.opengles2.texture"

const SDL_PROP_TEXTURE_OPENGLES2_TEXTURE_UV_NUMBER = "SDL.texture.opengles2.texture_uv"

const SDL_PROP_TEXTURE_OPENGLES2_TEXTURE_U_NUMBER = "SDL.texture.opengles2.texture_u"

const SDL_PROP_TEXTURE_OPENGLES2_TEXTURE_V_NUMBER = "SDL.texture.opengles2.texture_v"

const SDL_PROP_TEXTURE_OPENGLES2_TEXTURE_TARGET_NUMBER = "SDL.texture.opengles2.target"

const SDL_PROP_TEXTURE_VULKAN_TEXTURE_NUMBER = "SDL.texture.vulkan.texture"

const SDL_PROP_TEXTURE_GPU_TEXTURE_POINTER = "SDL.texture.gpu.texture"

const SDL_PROP_TEXTURE_GPU_TEXTURE_UV_POINTER = "SDL.texture.gpu.texture_uv"

const SDL_PROP_TEXTURE_GPU_TEXTURE_U_POINTER = "SDL.texture.gpu.texture_u"

const SDL_PROP_TEXTURE_GPU_TEXTURE_V_POINTER = "SDL.texture.gpu.texture_v"

const SDL_RENDERER_VSYNC_DISABLED = 0

const SDL_RENDERER_VSYNC_ADAPTIVE = -1

const SDL_DEBUG_TEXT_FONT_CHARACTER_SIZE = 8

const SDL_STANDARD_GRAVITY = Float32(9.80665)

const SDL_MAX_UINT8 = Uint8(0xff)

const SDL_MIN_UINT8 = Uint8(0x00)

const SDL_MAX_UINT16 = Uint16(0xffff)

const SDL_MIN_UINT16 = Uint16(0x0000)

const SDL_MAX_UINT32 = Uint32(Cuint(0xffffffff))

const SDL_MIN_UINT32 = Uint32(0x00000000)

const SDL_MAX_UINT64 = SDL_UINT64_C(0xffffffffffffffff)

const SDL_MIN_UINT64 = SDL_UINT64_C(0x0000000000000000)

const SDL_INVALID_UNICODE_CODEPOINT = 0xfffd

const SDL_PI_D = 3.141592653589793

const SDL_PI_F = Float32(3.141592653589793)

const SDL_SURFACE_PREALLOCATED = Cuint(0x00000001)

const SDL_SURFACE_LOCK_NEEDED = Cuint(0x00000002)

const SDL_SURFACE_LOCKED = Cuint(0x00000004)

const SDL_SURFACE_SIMD_ALIGNED = Cuint(0x00000008)

const SDL_PROP_SURFACE_SDR_WHITE_POINT_FLOAT = "SDL.surface.SDR_white_point"

const SDL_PROP_SURFACE_HDR_HEADROOM_FLOAT = "SDL.surface.HDR_headroom"

const SDL_PROP_SURFACE_TONEMAP_OPERATOR_STRING = "SDL.surface.tonemap"

const SDL_PROP_SURFACE_HOTSPOT_X_NUMBER = "SDL.surface.hotspot.x"

const SDL_PROP_SURFACE_HOTSPOT_Y_NUMBER = "SDL.surface.hotspot.y"

const SDL_PROP_SURFACE_ROTATION_FLOAT = "SDL.surface.rotation"

const SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER = "SDL.thread.create.entry_function"

const SDL_PROP_THREAD_CREATE_NAME_STRING = "SDL.thread.create.name"

const SDL_PROP_THREAD_CREATE_USERDATA_POINTER = "SDL.thread.create.userdata"

const SDL_PROP_THREAD_CREATE_STACKSIZE_NUMBER = "SDL.thread.create.stacksize"

const SDL_MS_PER_SECOND = 1000

const SDL_US_PER_SECOND = 1000000

const SDL_NS_PER_SECOND = Clonglong(1000000000)

const SDL_NS_PER_MS = 1000000

const SDL_NS_PER_US = 1000

const SDL_TRAYENTRY_BUTTON = Cuint(0x00000001)

const SDL_TRAYENTRY_CHECKBOX = Cuint(0x00000002)

const SDL_TRAYENTRY_SUBMENU = Cuint(0x00000004)

const SDL_TRAYENTRY_DISABLED = Cuint(0x80000000)

const SDL_TRAYENTRY_CHECKED = Cuint(0x40000000)

const SDL_MAJOR_VERSION = 3

const SDL_MINOR_VERSION = 4

const SDL_MICRO_VERSION = 22

const SDL_VERSION = SDL_VERSIONNUM(SDL_MAJOR_VERSION, SDL_MINOR_VERSION, SDL_MICRO_VERSION)

const SDL_PROP_GLOBAL_VIDEO_WAYLAND_WL_DISPLAY_POINTER = "SDL.video.wayland.wl_display"

const SDL_WINDOW_FULLSCREEN = SDL_UINT64_C(0x0000000000000001)

const SDL_WINDOW_OPENGL = SDL_UINT64_C(0x0000000000000002)

const SDL_WINDOW_OCCLUDED = SDL_UINT64_C(0x0000000000000004)

const SDL_WINDOW_HIDDEN = SDL_UINT64_C(0x0000000000000008)

const SDL_WINDOW_BORDERLESS = SDL_UINT64_C(0x0000000000000010)

const SDL_WINDOW_RESIZABLE = SDL_UINT64_C(0x0000000000000020)

const SDL_WINDOW_MINIMIZED = SDL_UINT64_C(0x0000000000000040)

const SDL_WINDOW_MAXIMIZED = SDL_UINT64_C(0x0000000000000080)

const SDL_WINDOW_MOUSE_GRABBED = SDL_UINT64_C(0x0000000000000100)

const SDL_WINDOW_INPUT_FOCUS = SDL_UINT64_C(0x0000000000000200)

const SDL_WINDOW_MOUSE_FOCUS = SDL_UINT64_C(0x0000000000000400)

const SDL_WINDOW_EXTERNAL = SDL_UINT64_C(0x0000000000000800)

const SDL_WINDOW_MODAL = SDL_UINT64_C(0x0000000000001000)

const SDL_WINDOW_HIGH_PIXEL_DENSITY = SDL_UINT64_C(0x0000000000002000)

const SDL_WINDOW_MOUSE_CAPTURE = SDL_UINT64_C(0x0000000000004000)

const SDL_WINDOW_MOUSE_RELATIVE_MODE = SDL_UINT64_C(0x0000000000008000)

const SDL_WINDOW_ALWAYS_ON_TOP = SDL_UINT64_C(0x0000000000010000)

const SDL_WINDOW_UTILITY = SDL_UINT64_C(0x0000000000020000)

const SDL_WINDOW_TOOLTIP = SDL_UINT64_C(0x0000000000040000)

const SDL_WINDOW_POPUP_MENU = SDL_UINT64_C(0x0000000000080000)

const SDL_WINDOW_KEYBOARD_GRABBED = SDL_UINT64_C(0x0000000000100000)

const SDL_WINDOW_FILL_DOCUMENT = SDL_UINT64_C(0x0000000000200000)

const SDL_WINDOW_VULKAN = SDL_UINT64_C(0x0000000010000000)

const SDL_WINDOW_METAL = SDL_UINT64_C(0x0000000020000000)

const SDL_WINDOW_TRANSPARENT = SDL_UINT64_C(0x0000000040000000)

const SDL_WINDOW_NOT_FOCUSABLE = SDL_UINT64_C(0x0000000080000000)

const SDL_WINDOWPOS_UNDEFINED_MASK = Cuint(0x1fff0000)

const SDL_WINDOWPOS_UNDEFINED = SDL_WINDOWPOS_UNDEFINED_DISPLAY(0)

const SDL_WINDOWPOS_CENTERED_MASK = Cuint(0x2fff0000)

const SDL_WINDOWPOS_CENTERED = SDL_WINDOWPOS_CENTERED_DISPLAY(0)

const SDL_GL_CONTEXT_PROFILE_CORE = 0x0001

const SDL_GL_CONTEXT_PROFILE_COMPATIBILITY = 0x0002

const SDL_GL_CONTEXT_PROFILE_ES = 0x0004

const SDL_GL_CONTEXT_DEBUG_FLAG = 0x0001

const SDL_GL_CONTEXT_FORWARD_COMPATIBLE_FLAG = 0x0002

const SDL_GL_CONTEXT_ROBUST_ACCESS_FLAG = 0x0004

const SDL_GL_CONTEXT_RESET_ISOLATION_FLAG = 0x0008

const SDL_GL_CONTEXT_RELEASE_BEHAVIOR_NONE = 0x0000

const SDL_GL_CONTEXT_RELEASE_BEHAVIOR_FLUSH = 0x0001

const SDL_GL_CONTEXT_RESET_NO_NOTIFICATION = 0x0000

const SDL_GL_CONTEXT_RESET_LOSE_CONTEXT = 0x0001

const SDL_PROP_DISPLAY_HDR_ENABLED_BOOLEAN = "SDL.display.HDR_enabled"

const SDL_PROP_DISPLAY_KMSDRM_PANEL_ORIENTATION_NUMBER = "SDL.display.KMSDRM.panel_orientation"

const SDL_PROP_DISPLAY_WAYLAND_WL_OUTPUT_POINTER = "SDL.display.wayland.wl_output"

const SDL_PROP_DISPLAY_WINDOWS_HMONITOR_POINTER = "SDL.display.windows.hmonitor"

const SDL_PROP_WINDOW_CREATE_ALWAYS_ON_TOP_BOOLEAN = "SDL.window.create.always_on_top"

const SDL_PROP_WINDOW_CREATE_BORDERLESS_BOOLEAN = "SDL.window.create.borderless"

const SDL_PROP_WINDOW_CREATE_CONSTRAIN_POPUP_BOOLEAN = "SDL.window.create.constrain_popup"

const SDL_PROP_WINDOW_CREATE_FOCUSABLE_BOOLEAN = "SDL.window.create.focusable"

const SDL_PROP_WINDOW_CREATE_EXTERNAL_GRAPHICS_CONTEXT_BOOLEAN = "SDL.window.create.external_graphics_context"

const SDL_PROP_WINDOW_CREATE_FLAGS_NUMBER = "SDL.window.create.flags"

const SDL_PROP_WINDOW_CREATE_FULLSCREEN_BOOLEAN = "SDL.window.create.fullscreen"

const SDL_PROP_WINDOW_CREATE_HEIGHT_NUMBER = "SDL.window.create.height"

const SDL_PROP_WINDOW_CREATE_HIDDEN_BOOLEAN = "SDL.window.create.hidden"

const SDL_PROP_WINDOW_CREATE_HIGH_PIXEL_DENSITY_BOOLEAN = "SDL.window.create.high_pixel_density"

const SDL_PROP_WINDOW_CREATE_MAXIMIZED_BOOLEAN = "SDL.window.create.maximized"

const SDL_PROP_WINDOW_CREATE_MENU_BOOLEAN = "SDL.window.create.menu"

const SDL_PROP_WINDOW_CREATE_METAL_BOOLEAN = "SDL.window.create.metal"

const SDL_PROP_WINDOW_CREATE_MINIMIZED_BOOLEAN = "SDL.window.create.minimized"

const SDL_PROP_WINDOW_CREATE_MODAL_BOOLEAN = "SDL.window.create.modal"

const SDL_PROP_WINDOW_CREATE_MOUSE_GRABBED_BOOLEAN = "SDL.window.create.mouse_grabbed"

const SDL_PROP_WINDOW_CREATE_OPENGL_BOOLEAN = "SDL.window.create.opengl"

const SDL_PROP_WINDOW_CREATE_PARENT_POINTER = "SDL.window.create.parent"

const SDL_PROP_WINDOW_CREATE_RESIZABLE_BOOLEAN = "SDL.window.create.resizable"

const SDL_PROP_WINDOW_CREATE_TITLE_STRING = "SDL.window.create.title"

const SDL_PROP_WINDOW_CREATE_TRANSPARENT_BOOLEAN = "SDL.window.create.transparent"

const SDL_PROP_WINDOW_CREATE_TOOLTIP_BOOLEAN = "SDL.window.create.tooltip"

const SDL_PROP_WINDOW_CREATE_UTILITY_BOOLEAN = "SDL.window.create.utility"

const SDL_PROP_WINDOW_CREATE_VULKAN_BOOLEAN = "SDL.window.create.vulkan"

const SDL_PROP_WINDOW_CREATE_WIDTH_NUMBER = "SDL.window.create.width"

const SDL_PROP_WINDOW_CREATE_X_NUMBER = "SDL.window.create.x"

const SDL_PROP_WINDOW_CREATE_Y_NUMBER = "SDL.window.create.y"

const SDL_PROP_WINDOW_CREATE_COCOA_WINDOW_POINTER = "SDL.window.create.cocoa.window"

const SDL_PROP_WINDOW_CREATE_COCOA_VIEW_POINTER = "SDL.window.create.cocoa.view"

const SDL_PROP_WINDOW_CREATE_WINDOWSCENE_POINTER = "SDL.window.create.uikit.windowscene"

const SDL_PROP_WINDOW_CREATE_WAYLAND_SURFACE_ROLE_CUSTOM_BOOLEAN = "SDL.window.create.wayland.surface_role_custom"

const SDL_PROP_WINDOW_CREATE_WAYLAND_CREATE_EGL_WINDOW_BOOLEAN = "SDL.window.create.wayland.create_egl_window"

const SDL_PROP_WINDOW_CREATE_WAYLAND_WL_SURFACE_POINTER = "SDL.window.create.wayland.wl_surface"

const SDL_PROP_WINDOW_CREATE_WIN32_HWND_POINTER = "SDL.window.create.win32.hwnd"

const SDL_PROP_WINDOW_CREATE_WIN32_PIXEL_FORMAT_HWND_POINTER = "SDL.window.create.win32.pixel_format_hwnd"

const SDL_PROP_WINDOW_CREATE_X11_WINDOW_NUMBER = "SDL.window.create.x11.window"

const SDL_PROP_WINDOW_CREATE_EMSCRIPTEN_CANVAS_ID_STRING = "SDL.window.create.emscripten.canvas_id"

const SDL_PROP_WINDOW_CREATE_EMSCRIPTEN_KEYBOARD_ELEMENT_STRING = "SDL.window.create.emscripten.keyboard_element"

const SDL_PROP_WINDOW_SHAPE_POINTER = "SDL.window.shape"

const SDL_PROP_WINDOW_HDR_ENABLED_BOOLEAN = "SDL.window.HDR_enabled"

const SDL_PROP_WINDOW_SDR_WHITE_LEVEL_FLOAT = "SDL.window.SDR_white_level"

const SDL_PROP_WINDOW_HDR_HEADROOM_FLOAT = "SDL.window.HDR_headroom"

const SDL_PROP_WINDOW_ANDROID_WINDOW_POINTER = "SDL.window.android.window"

const SDL_PROP_WINDOW_ANDROID_SURFACE_POINTER = "SDL.window.android.surface"

const SDL_PROP_WINDOW_UIKIT_WINDOW_POINTER = "SDL.window.uikit.window"

const SDL_PROP_WINDOW_UIKIT_METAL_VIEW_TAG_NUMBER = "SDL.window.uikit.metal_view_tag"

const SDL_PROP_WINDOW_UIKIT_OPENGL_FRAMEBUFFER_NUMBER = "SDL.window.uikit.opengl.framebuffer"

const SDL_PROP_WINDOW_UIKIT_OPENGL_RENDERBUFFER_NUMBER = "SDL.window.uikit.opengl.renderbuffer"

const SDL_PROP_WINDOW_UIKIT_OPENGL_RESOLVE_FRAMEBUFFER_NUMBER = "SDL.window.uikit.opengl.resolve_framebuffer"

const SDL_PROP_WINDOW_KMSDRM_DEVICE_INDEX_NUMBER = "SDL.window.kmsdrm.dev_index"

const SDL_PROP_WINDOW_KMSDRM_DRM_FD_NUMBER = "SDL.window.kmsdrm.drm_fd"

const SDL_PROP_WINDOW_KMSDRM_GBM_DEVICE_POINTER = "SDL.window.kmsdrm.gbm_dev"

const SDL_PROP_WINDOW_COCOA_WINDOW_POINTER = "SDL.window.cocoa.window"

const SDL_PROP_WINDOW_COCOA_METAL_VIEW_TAG_NUMBER = "SDL.window.cocoa.metal_view_tag"

const SDL_PROP_WINDOW_OPENVR_OVERLAY_ID_NUMBER = "SDL.window.openvr.overlay_id"

const SDL_PROP_WINDOW_VIVANTE_DISPLAY_POINTER = "SDL.window.vivante.display"

const SDL_PROP_WINDOW_VIVANTE_WINDOW_POINTER = "SDL.window.vivante.window"

const SDL_PROP_WINDOW_VIVANTE_SURFACE_POINTER = "SDL.window.vivante.surface"

const SDL_PROP_WINDOW_WIN32_HWND_POINTER = "SDL.window.win32.hwnd"

const SDL_PROP_WINDOW_WIN32_HDC_POINTER = "SDL.window.win32.hdc"

const SDL_PROP_WINDOW_WIN32_INSTANCE_POINTER = "SDL.window.win32.instance"

const SDL_PROP_WINDOW_WAYLAND_DISPLAY_POINTER = "SDL.window.wayland.display"

const SDL_PROP_WINDOW_WAYLAND_SURFACE_POINTER = "SDL.window.wayland.surface"

const SDL_PROP_WINDOW_WAYLAND_VIEWPORT_POINTER = "SDL.window.wayland.viewport"

const SDL_PROP_WINDOW_WAYLAND_EGL_WINDOW_POINTER = "SDL.window.wayland.egl_window"

const SDL_PROP_WINDOW_WAYLAND_XDG_SURFACE_POINTER = "SDL.window.wayland.xdg_surface"

const SDL_PROP_WINDOW_WAYLAND_XDG_TOPLEVEL_POINTER = "SDL.window.wayland.xdg_toplevel"

const SDL_PROP_WINDOW_WAYLAND_XDG_TOPLEVEL_EXPORT_HANDLE_STRING = "SDL.window.wayland.xdg_toplevel_export_handle"

const SDL_PROP_WINDOW_WAYLAND_XDG_POPUP_POINTER = "SDL.window.wayland.xdg_popup"

const SDL_PROP_WINDOW_WAYLAND_XDG_POSITIONER_POINTER = "SDL.window.wayland.xdg_positioner"

const SDL_PROP_WINDOW_X11_DISPLAY_POINTER = "SDL.window.x11.display"

const SDL_PROP_WINDOW_X11_SCREEN_NUMBER = "SDL.window.x11.screen"

const SDL_PROP_WINDOW_X11_WINDOW_NUMBER = "SDL.window.x11.window"

const SDL_PROP_WINDOW_EMSCRIPTEN_CANVAS_ID_STRING = "SDL.window.emscripten.canvas_id"

const SDL_PROP_WINDOW_EMSCRIPTEN_KEYBOARD_ELEMENT_STRING = "SDL.window.emscripten.keyboard_element"

const SDL_WINDOW_SURFACE_VSYNC_DISABLED = 0

const SDL_WINDOW_SURFACE_VSYNC_ADAPTIVE = -1

const SDL_ELF_NOTE_DLOPEN_PRIORITY_SUGGESTED = "suggested"

const SDL_ELF_NOTE_DLOPEN_PRIORITY_RECOMMENDED = "recommended"

const SDL_ELF_NOTE_DLOPEN_PRIORITY_REQUIRED = "required"

const SDL_ELF_NOTE_DLOPEN_VENDOR = "FDO"

const SDL_ELF_NOTE_DLOPEN_TYPE = Cuint(0x407c0c0a)

const SDL_TTF_MAJOR_VERSION = 3

const SDL_TTF_MINOR_VERSION = 2

const SDL_TTF_MICRO_VERSION = 2

const SDL_TTF_VERSION = SDL_VERSIONNUM(SDL_TTF_MAJOR_VERSION, SDL_TTF_MINOR_VERSION, SDL_TTF_MICRO_VERSION)

const TTF_PROP_FONT_CREATE_FILENAME_STRING = "SDL_ttf.font.create.filename"

const TTF_PROP_FONT_CREATE_IOSTREAM_POINTER = "SDL_ttf.font.create.iostream"

const TTF_PROP_FONT_CREATE_IOSTREAM_OFFSET_NUMBER = "SDL_ttf.font.create.iostream.offset"

const TTF_PROP_FONT_CREATE_IOSTREAM_AUTOCLOSE_BOOLEAN = "SDL_ttf.font.create.iostream.autoclose"

const TTF_PROP_FONT_CREATE_SIZE_FLOAT = "SDL_ttf.font.create.size"

const TTF_PROP_FONT_CREATE_FACE_NUMBER = "SDL_ttf.font.create.face"

const TTF_PROP_FONT_CREATE_HORIZONTAL_DPI_NUMBER = "SDL_ttf.font.create.hdpi"

const TTF_PROP_FONT_CREATE_VERTICAL_DPI_NUMBER = "SDL_ttf.font.create.vdpi"

const TTF_PROP_FONT_CREATE_EXISTING_FONT = "SDL_ttf.font.create.existing_font"

const TTF_PROP_FONT_OUTLINE_LINE_CAP_NUMBER = "SDL_ttf.font.outline.line_cap"

const TTF_PROP_FONT_OUTLINE_LINE_JOIN_NUMBER = "SDL_ttf.font.outline.line_join"

const TTF_PROP_FONT_OUTLINE_MITER_LIMIT_NUMBER = "SDL_ttf.font.outline.miter_limit"

const TTF_STYLE_NORMAL = 0x00

const TTF_STYLE_BOLD = 0x01

const TTF_STYLE_ITALIC = 0x02

const TTF_STYLE_UNDERLINE = 0x04

const TTF_STYLE_STRIKETHROUGH = 0x08

const TTF_FONT_WEIGHT_THIN = 100

const TTF_FONT_WEIGHT_EXTRA_LIGHT = 200

const TTF_FONT_WEIGHT_LIGHT = 300

const TTF_FONT_WEIGHT_NORMAL = 400

const TTF_FONT_WEIGHT_MEDIUM = 500

const TTF_FONT_WEIGHT_SEMI_BOLD = 600

const TTF_FONT_WEIGHT_BOLD = 700

const TTF_FONT_WEIGHT_EXTRA_BOLD = 800

const TTF_FONT_WEIGHT_BLACK = 900

const TTF_FONT_WEIGHT_EXTRA_BLACK = 950

const TTF_PROP_RENDERER_TEXT_ENGINE_RENDERER = "SDL_ttf.renderer_text_engine.create.renderer"

const TTF_PROP_RENDERER_TEXT_ENGINE_ATLAS_TEXTURE_SIZE = "SDL_ttf.renderer_text_engine.create.atlas_texture_size"

const TTF_PROP_GPU_TEXT_ENGINE_DEVICE = "SDL_ttf.gpu_text_engine.create.device"

const TTF_PROP_GPU_TEXT_ENGINE_ATLAS_TEXTURE_SIZE = "SDL_ttf.gpu_text_engine.create.atlas_texture_size"

const TTF_SUBSTRING_DIRECTION_MASK = 0x000000ff

const TTF_SUBSTRING_TEXT_START = 0x00000100

const TTF_SUBSTRING_LINE_START = 0x00000200

const TTF_SUBSTRING_LINE_END = 0x00000400

const TTF_SUBSTRING_TEXT_END = 0x00000800

const SDL_IMAGE_MAJOR_VERSION = 3

const SDL_IMAGE_MINOR_VERSION = 4

const SDL_IMAGE_MICRO_VERSION = 8

const SDL_IMAGE_VERSION = SDL_VERSIONNUM(SDL_IMAGE_MAJOR_VERSION, SDL_IMAGE_MINOR_VERSION, SDL_IMAGE_MICRO_VERSION)

const IMG_PROP_ANIMATION_ENCODER_CREATE_FILENAME_STRING = "SDL_image.animation_encoder.create.filename"

const IMG_PROP_ANIMATION_ENCODER_CREATE_IOSTREAM_POINTER = "SDL_image.animation_encoder.create.iostream"

const IMG_PROP_ANIMATION_ENCODER_CREATE_IOSTREAM_AUTOCLOSE_BOOLEAN = "SDL_image.animation_encoder.create.iostream.autoclose"

const IMG_PROP_ANIMATION_ENCODER_CREATE_TYPE_STRING = "SDL_image.animation_encoder.create.type"

const IMG_PROP_ANIMATION_ENCODER_CREATE_QUALITY_NUMBER = "SDL_image.animation_encoder.create.quality"

const IMG_PROP_ANIMATION_ENCODER_CREATE_TIMEBASE_NUMERATOR_NUMBER = "SDL_image.animation_encoder.create.timebase.numerator"

const IMG_PROP_ANIMATION_ENCODER_CREATE_TIMEBASE_DENOMINATOR_NUMBER = "SDL_image.animation_encoder.create.timebase.denominator"

const IMG_PROP_ANIMATION_ENCODER_CREATE_AVIF_MAX_THREADS_NUMBER = "SDL_image.animation_encoder.create.avif.max_threads"

const IMG_PROP_ANIMATION_ENCODER_CREATE_AVIF_KEYFRAME_INTERVAL_NUMBER = "SDL_image.animation_encoder.create.avif.keyframe_interval"

const IMG_PROP_ANIMATION_ENCODER_CREATE_GIF_USE_LUT_BOOLEAN = "SDL_image.animation_encoder.create.gif.use_lut"

const IMG_PROP_ANIMATION_DECODER_CREATE_FILENAME_STRING = "SDL_image.animation_decoder.create.filename"

const IMG_PROP_ANIMATION_DECODER_CREATE_IOSTREAM_POINTER = "SDL_image.animation_decoder.create.iostream"

const IMG_PROP_ANIMATION_DECODER_CREATE_IOSTREAM_AUTOCLOSE_BOOLEAN = "SDL_image.animation_decoder.create.iostream.autoclose"

const IMG_PROP_ANIMATION_DECODER_CREATE_TYPE_STRING = "SDL_image.animation_decoder.create.type"

const IMG_PROP_ANIMATION_DECODER_CREATE_TIMEBASE_NUMERATOR_NUMBER = "SDL_image.animation_decoder.create.timebase.numerator"

const IMG_PROP_ANIMATION_DECODER_CREATE_TIMEBASE_DENOMINATOR_NUMBER = "SDL_image.animation_decoder.create.timebase.denominator"

const IMG_PROP_ANIMATION_DECODER_CREATE_AVIF_MAX_THREADS_NUMBER = "SDL_image.animation_decoder.create.avif.max_threads"

const IMG_PROP_ANIMATION_DECODER_CREATE_AVIF_ALLOW_INCREMENTAL_BOOLEAN = "SDL_image.animation_decoder.create.avif.allow_incremental"

const IMG_PROP_ANIMATION_DECODER_CREATE_AVIF_ALLOW_PROGRESSIVE_BOOLEAN = "SDL_image.animation_decoder.create.avif.allow_progressive"

const IMG_PROP_ANIMATION_DECODER_CREATE_GIF_TRANSPARENT_COLOR_INDEX_NUMBER = "SDL_image.animation_encoder.create.gif.transparent_color_index"

const IMG_PROP_ANIMATION_DECODER_CREATE_GIF_NUM_COLORS_NUMBER = "SDL_image.animation_encoder.create.gif.num_colors"

const IMG_PROP_METADATA_IGNORE_PROPS_BOOLEAN = "SDL_image.metadata.ignore_props"

const IMG_PROP_METADATA_DESCRIPTION_STRING = "SDL_image.metadata.description"

const IMG_PROP_METADATA_COPYRIGHT_STRING = "SDL_image.metadata.copyright"

const IMG_PROP_METADATA_TITLE_STRING = "SDL_image.metadata.title"

const IMG_PROP_METADATA_AUTHOR_STRING = "SDL_image.metadata.author"

const IMG_PROP_METADATA_CREATION_TIME_STRING = "SDL_image.metadata.creation_time"

const IMG_PROP_METADATA_FRAME_COUNT_NUMBER = "SDL_image.metadata.frame_count"

const IMG_PROP_METADATA_LOOP_COUNT_NUMBER = "SDL_image.metadata.loop_count"

