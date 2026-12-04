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

