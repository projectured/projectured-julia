# The SDL backend runs on SDL 3

Status: DECIDED, 2026-12-02. The owner chose D1 (a) with (c) until the recipes are in
the registry, D2 (a), D3 (b), D4 (a) with
Wayland right after, D5 (a) and (b) later, D6 (a), which the probe of step 0.3 confirmed
(§3.7), D7 (a), and D8 (a) (§4). Step 0 is done (§3.7, §3.8), and step 2 is done on the branch `sdl3-library`;
the recipes of step 1 and the port of step 3 are next.

## 1. The purpose

The owner, 2026-11-27, after the first start of the IDE on a Wayland desktop: "why
is it an X window, is it 1996?", then "why SDL2? no julia bindings, or...? and even
then, can't SDL3 be used under the hood with a compat library?". After a test
through sdl2-compat (§3.6): "leave the wayland and SDL3 thing behind, SDL2 works
okay for now". On 2026-12-02, after popups opened on the wrong monitor (§3.3): "let's
go ahead with planning out the SDL3 migration more deeply".

When this plan is done:

- `ProjecturedSDL` calls the SDL 3 API, through SDL 3 libraries that a JLL ships, and
  no package of this repository depends on SDL 2.
- On a Wayland desktop each window of the editor is a Wayland window. At a
  fractional scale the text is drawn at the pixels of the display, not scaled by
  XWayland.
- The backend gets each monitor, its usable area and its content scale from SDL.
  The workarounds of §3.3 are gone.
- A popup, a menu and a tooltip are popup windows of SDL 3, with a parent window and
  an offset in the frame of that parent. On Wayland they stand at the right place.
- CI runs the SDL suite on SDL 3, and a person checks each platform by the list of
  §6.

### 1.1 Why SDL 3, in the order of their weight

1. **Native Wayland.** `SDL2_jll` has no Wayland driver (§3.1), so on a Wayland
   desktop every window runs under XWayland. Where the compositor scales an X11
   window by a fractional factor after it is drawn, as GNOME does, the text blurs.
   KDE can leave the scale to an X11 program instead, and the backend reads it from
   `Xft.dpi`. Not measured here: the owner uses the scale 1. SDL 3 draws a Wayland
   window at the scale of its display on every compositor.
2. **Displays and scale from SDL.** SDL 3 reports each display, its usable area and
   its content scale, on X11 and on Wayland (§3.5). The backend measures the density
   itself today (`_detect_display_density!`, `_measure_pixels_per_window_unit` in
   [SdlBackend.jl](../../source/backend/sdl/SdlBackend.jl)), and asks `xrandr` for
   the monitors (§3.3).
3. **Maintenance.** New features of SDL go into SDL 3, and SDL 2 gets releases of
   fixes (2.32.x). Fedora 45 ships SDL 2 as sdl2-compat over SDL 3 (§3.6).
4. **Popups with a parent.** SDL 3 requires a parent for a menu and a tooltip on every
   platform (§3.4). This is a cost of the port and also the fix of the popups on
   Wayland and of the focus of a popup on macOS.

§7 lists what SDL 3 makes possible after the port. It is not part of this plan.

## 2. The words of this plan

- **SDL 2 API, SDL 3 API.** The functions of the C headers of SDL 2.x and SDL 3.x.
  They differ in names, signatures, return values and the layout of `SDL_Event`.
- **sdl2-compat.** A library that implements the SDL 2 API on top of SDL 3.
- **Popup window.** A window that `SDL_CreatePopupWindow` makes: a tooltip or a menu,
  with a parent window, at an offset in the frame of the parent.
- **Parent, offset.** The window that a popup window belongs to, and the place of the
  popup relative to the top left corner of the parent.
- **Bindings.** The Julia declarations of the C functions, types and constants that
  the backend calls.
- **The port branch.** The branch on which `ProjecturedSDL` moves to SDL 3 in place
  (§4, D3).

## 3. What is there now

### 3.1 The libraries

- `SDL2_jll` 2.32.10, `SDL2_ttf_jll` and `SDL2_image_jll` come from the recipes of
  Yggdrasil, the build repository of the Julia JLL packages.
- The library of `SDL2_jll` holds the X11 driver only. It has no Wayland driver, no
  XRandR and no Xinerama. The recipe names `Xorg_libXrandr_jll` and
  `Xorg_libXinerama_jll` as dependencies, and `strings` on the built library finds
  neither: a declared dependency is not a compiled feature.
- `SimpleDirectMediaLayer` 0.5.0 binds the SDL 2 API.
- On 2026-12-02 the General registry has no `SDL3_jll`, `SDL3_ttf_jll` or
  `SDL3_image_jll`, and Yggdrasil has no recipe for them. A search of GitHub finds
  three Julia repositories for SDL 3, each with no stars and no release.
- The registry has each dependency that an SDL 3 recipe needs: `Wayland_jll` 1.24,
  `Wayland_protocols_jll` 1.44, `xkbcommon_jll` 1.13, `libdecor_jll` 0.2.2,
  `Libglvnd_jll` 1.7.1, `Xorg_libXrandr_jll`, `Xorg_libXinerama_jll`,
  `Xorg_libXi_jll`, `Xorg_libXfixes_jll`, `Xorg_libXScrnSaver_jll`,
  `FreeType2_jll`, `HarfBuzz_jll`, `Dbus_jll`.

### 3.2 The code that the port reaches

- [SdlBackend.jl](../../source/backend/sdl/SdlBackend.jl), `SdlHeldFrames.jl` and
  `SdlWorkload.jl` call 99 functions of SDL, SDL_ttf and SDL_image, at 353 call
  sites. §5.3 maps each one to SDL 3.
- Direct calls: `TTF_GlyphMetrics32` and `TTF_RenderGlyph32_Blended`,
  `SDL_GetWindowWMInfo` read by byte offset, `SDL_WaitEventTimeout`, the buffer age
  from EGL and GLX (`_back_buffer_age`), the Objective-C runtime on macOS
  (`_refuse_key_focus!`, 12 calls), and Xlib on X11.
- The tests of the backend build SDL 2 events and call SDL 2 directly: about 150 lines
  in `test/backend/sdl/`, and `WindowFrameGuardTest.jl` and
  `IntegrationLoadingTest.jl` in `test/projectured/`.
- Other packages: `ProjecturedVideo` records with the offscreen renderer of the
  backend. `ProjecturedIntegrations` loads `ProjecturedSDL` when
  `SimpleDirectMediaLayer` is loaded. The builder keeps stand-ins and lists of
  libraries for `SDL2_jll` (`ProjecturedProgram.jl`, `Executable.jl`), and
  [package-rules.md](../../documentation/rule/package-rules.md) names
  `SDL2_jll` and `SimpleDirectMediaLayer` in its table of third-party dependencies.
  In omnet-julia, `IdeWorkloadTest.jl` records calls of the backend.
- The screen layer computes the place of a popup from the box of its window and an
  offset (`_open_popup_window` in
  [ScreenToScreen.jl](../../source/platform/screen/ScreenToScreen.jl)). Then
  `compute_anchored_place` in
  [WindowPlacement.jl](../../source/platform/screen/WindowPlacement.jl) moves it
  above its anchor or inside the area of a display. The window document stores a
  place on the screen and no parent.

### 3.3 The workarounds for SDL 2 that the port removes

- `_read_x11_monitors` reads the monitors from `xrandr --listmonitors`, because SDL 2
  sees one display that spans them (on the branch `ta`).
- `_set_x11_window_background!` gives an X11 window a background, because the
  compositor showed a menu that the bar resized in place black for a frame (on the
  branch `ta`). The port checks whether SDL 3 needs it.
- `_refuse_key_focus!` replaces two methods of `SDLWindow` on macOS so that a popup
  takes no key focus. An SDL 3 popup window with `SDL_WINDOW_NOT_FOCUSABLE` takes no
  focus on any platform (§3.4).
- The stand-in of the builder whose `eager_mode()` opens the libraries that
  `SDL2_jll` loads by name.

### 3.4 The popup window of SDL 3

From `SDL_video.h` of SDL 3.4:

- `SDL_WINDOW_TOOLTIP` and `SDL_WINDOW_POPUP_MENU` require a parent. A window with
  either flag must come from `SDL_CreatePopupWindow(parent, offset_x, offset_y, w, h,
  flags)`. The parent is a toplevel window or another popup window.
- The offset is relative to the top left corner of the parent.
- A popup window can not change its parent.
- SDL keeps a popup window inside the bounds of the display by default
  (`SDL_PROP_WINDOW_CREATE_CONSTRAIN_POPUP_BOOLEAN`). The sources of SDL 3.4.0 show
  that it slides the popup and never moves it to the other side of its anchor. On
  X11 it uses the whole bounds of the display, so a panel is not avoided. On Wayland
  it gives the compositor an `xdg_positioner` with `SLIDE_X` and `SLIDE_Y` and no
  flip.
- `SDL_GetWindowPosition` and `SDL_SetWindowPosition` of a popup window are in the
  frame of its parent, by the sources; the header does not say it.
- The topmost popup menu takes the key focus, unless it has
  `SDL_WINDOW_NOT_FOCUSABLE`.
- When the parent is hidden or destroyed, SDL hides or destroys each popup window of
  it.
- The `offscreen` and `dummy` video drivers make no popup window: the call fails with
  "That operation is not supported". A probe on this machine on 2026-12-02 showed it
  for both, and showed a popup window under `x11`. The SDL suite and CI run under
  `offscreen`, and the precompile workload of the backend under `dummy`.

### 3.5 SDL 3 on the machine of the owner

A probe on 2026-12-02 called the SDL 3.4.20 of Fedora directly, with a hidden window:

- Video drivers: `wayland, x11, kmsdrm, offscreen, dummy, evdev`. On a Wayland
  desktop SDL picks `wayland`.
- Displays: two, with their places and sizes, under `wayland` and under `x11`. Under
  `x11` the usable area leaves out the panel.
- Render drivers, in the order SDL tries them: `opengl, opengles2, vulkan, gpu,
  software`. SDL picks `opengl` under both drivers.

### 3.6 The test through sdl2-compat, 2026-11-27

The IDE ran on the sdl2-compat of Fedora, as a native Wayland window. The text was
sharp. Two faults:

1. **Stale pixels.** A pane showed a new list left of a vertical cut and the cards of
   an older paint right of it. The likely cause is H1 of the function map: a probe on
   2026-12-02 showed that the sdl2-compat of Fedora moves a clip that was set at
   scale 1 when the scale changes, as SDL 3 does. A clip of 10 by 10 pixels at
   (10, 10) became 40 by 40 at (40, 40) at the scale 4. The backend sets each clip of
   a partial paint at scale 1 and paints at the scale of its supersample, so a
   partial paint away from the origin painted at another place. The second suspect
   is `_back_buffer_age`.
2. **Popups at the wrong place, and closing.** The SDL 2 API has no parent for a
   popup, so the backend placed it on the screen. A Wayland client does not know the
   place of its window, and SDL answers `0, 0`.

How to run against sdl2-compat with no change to either repository:

1. Make a folder with a `Project.toml` that names `SDL2_jll` in `[deps]`, and a
   `LocalPreferences.toml` with `[SDL2_jll]` and
   `libsdl2_path = "/usr/lib64/libSDL2-2.0.so.0"`.
2. Put the folder on the load path: `JULIA_LOAD_PATH="@:<folder>:@stdlib"`.
   Julia merges the preferences of each environment of the load path that names the
   package.

The preference can not go into the app package, because the builder writes its
`LocalPreferences.toml` again at each start. The packages above `SDL2_jll` compile
again, once on the way in and once on the way back.

### 3.7 The popup windows on the machine of the owner, step 0.3, 2026-12-02

A probe called the SDL 3.4.20 of Fedora directly under `x11` and under `wayland`, on
KDE with two displays. It made a toplevel window of 600×400 and popup windows of it,
and it read the place of each popup from SDL and the colour of the screen at its
centre, from a screenshot that it deleted at once.

- **The frame.** `SDL_GetWindowPosition` of a popup answers its offset from its
  parent, on both drivers. The colour of the screen confirmed each place.
- **A submenu follows its menu.** A submenu is a popup of the menu. When
  `SDL_SetWindowPosition` moved the menu, the submenu moved with it, on both drivers.
- **The focus.** A menu with `SDL_WINDOW_NOT_FOCUSABLE` and a tooltip left the key
  focus in the toplevel window, on both drivers (D5 a). A menu without it took the
  focus, and the toplevel window had it back when the menu went (D5 b).
- **Past the bottom and the right of the display, under `x11`.** A menu at the
  offset (20, 1920) slid up until its bottom met the bottom of the display, over
  the panel. A menu at the offset (1920, 40) slid left until its right side met the
  right side of the display of its parent; it did not go to the other display. A
  menu that crossed the bottom of the display from inside a window 1000 high slid
  the same way. None moved to the other side of its anchor.
- **The same under `wayland`.** SDL moves an offset that lies outside the parent to
  the edge of the parent: (20, 1920) became (20, 400), just below the window, and
  (1920, 40) became (600, 40), just right of it. A menu that crossed the bottom of
  the display from inside a window 1000 high (offset (20, 950), 300 high) stood at
  (20, 716): the compositor slid it up, and did not move it above its anchor. Its
  bottom then met the top of the panel if the window stood under a title bar of 28
  pixels, as under `x11`; a Wayland client can not know the place of its window, so
  this is not certain. Under `wayland` the usable bounds of a display are the whole
  display.
- **A show twice under `x11`.** Each popup window got `SHOWN`, `HIDDEN` and `SHOWN`
  when it was made. Under `wayland` it got one `SHOWN`.

So D6 (a) stands: on X11 the backend keeps its own placement, which SDL would
otherwise spread over the panel, and on Wayland the compositor slides a menu inside
the usable area and never flips it.

### 3.8 The SDL suite through sdl2-compat, step 0.1, 2026-12-02 and 2026-12-04

`test_sdl()` ran with `SDL_VIDEODRIVER=offscreen` on the sdl2-compat 2.32.74 of
Fedora, by the recipe of §3.6, over SDL 3.4.20 and then 3.4.22. The baseline, the
same suite on `SDL2_jll` at the same commit, passed: 1396 pass, 5 broken by their
markers, no `Fail` and no `Error`. So each failure below is a difference of SDL 3 or
of sdl2-compat.

- **H1 shows.** About 25 checks of `PartialPaintTest` and one of
  `LaidOutCanvasTest` fail: a partial paint differs from the full paint, each time
  with a scale, a viewport or a clip away from the origin. This is fault 1 of §3.6,
  so step 0.2 is not needed for it.
- **H6 shows, twice.** Six checks of `InputCoalescingTest` fail on the wheel events
  that the tests push in the layout of SDL 2. The tests fill the whole notches and
  leave the fraction 0, and SDL 3 keeps only the fraction, so a turn arrives with no
  count; a real wheel fills both. And a pushed `SDL_TEXTINPUT` event kills the
  process: a probe of 2026-12-04 pushed each kind of event that the workload pushes,
  and only the text event died, in `libSDL3` called from `SDL_PushEvent` of
  sdl2-compat. In SDL 3 the text of the event is a pointer, so the port pushes text
  in memory of SDL (`SDL_AllocateEventMemory`). The death stopped the run in
  `test_sdl_workload` both times, so the parts after it did not run.
- **No tooltip and no popup window.** A window with `SDL_WINDOW_TOOLTIP` or
  `SDL_WINDOW_POPUP_MENU` is not made at all, with an empty error, under `offscreen`
  and under `x11`: SDL 3 wants a parent, and the SDL 2 API can not name one. A plain
  window and a floating window are made. In `test_native_window`, 11 testsets fail
  from this, the later ones with "Invalid window". This also explains part of fault 2
  of §3.6.
- **A place in window units.** Two checks of "a window takes the place that the
  window manager gives it" got the place unscaled (100 for 150, 200 for 300).
  Part 6 of step 3 reads the place again, with the density of SDL 3.

Each difference but the last is in the function map or in §3.4 already (H1, H6,
the parent of a popup). The parts after `test_sdl_workload` were not measured,
because sdl2-compat can not push a text event; the port measures them on SDL 3
itself. Step 0.1 is done, and step 0.2 is not needed.

## 4. Decisions of the owner

Each decision names the ways, and the first way is the recommendation.

**D1. Where the SDL 3 libraries come from.**

- (a) Recipes in Yggdrasil for `SDL3`, `SDL3_ttf` and `SDL3_image`. A pull request
  there is reviewed by the maintainers of Yggdrasil, so the wait is out of the hands
  of this project. Every Julia user can use the result.
- (b) A JLL repository of this organization, built with BinaryBuilder. No wait, and
  this project maintains it.
- (c) The libraries of the system, through a preference. Good for the work of steps
  1 to 3; a binary that ships to another machine can not depend on it.

Recommended: (a), with (c) for the work until the JLLs are in the registry.

**Decided: (a), with (c) until the recipes are in the registry**, 2026-12-02.

**D2. Where the bindings come from.**

- (a) Generated with Clang.jl from the headers, kept to the functions, types and
  constants that the backend calls, in a package of this repository. It compiles
  with `juliac --trim`, because each call names its library as a constant.
- (b) A third-party package. None is maintained (§3.1).

Recommended: (a). **Decided: (a)**, 2026-12-02.

**D3. How `main` stays green during the port.**

- (a) A peer package next to `ProjecturedSDL`, with its own copy of the tests. The
  default backend switches to it at parity, and then `ProjecturedSDL` on SDL 2 goes.
  Every commit on `main` runs, and the two backends can be compared on one machine.
  The cost is a copy of about 7400 lines for the time of the port.
- (b) The port in place, on a branch that lands at the end. No copy, and one land
  that changes the whole backend at once.

Recommended: (a). **Decided: (b)**, 2026-12-02. So the two backends never live in
one package graph, and no test compares them on one machine; the reference
screenshots of SDL 2 are the comparison. The branch does not pass the SDL suite
from the start of step 3 until parts 1 to 3 of it are done (step 3).

**D4. The first milestone.**

- (a) Parity on X11 and offscreen first, with popup windows, then Wayland. The SDL
  suite and the reference screenshots check the first part, and the owner can use
  the IDE all the time.
- (b) Wayland first.

Recommended: (a). **Decided: (a)**, 2026-12-02, with Wayland right after: the
plan is not done until step 5 is (§5, the order).

**D5. The focus of a popup.**

- (a) A popup window gets `SDL_WINDOW_NOT_FOCUSABLE`. The keys stay in the window
  under it and the window manager of the screen gives them to the popup, as today.
- (b) A menu takes the focus, as SDL 3 does by default. The keys of a menu go to its
  window directly, and the forward of the keys in the screen layer goes.

Recommended: (a) for the port. (b) is a later choice.

**Decided: (a) for the port, and (b) after it**, 2026-12-02 (§7).

**D6. Who keeps a popup on the display.**

Today `compute_anchored_place` moves a menu above its anchor when the display has no
room below, and slides it inside the usable area. SDL 3 only slides, and on X11 over
the whole display (§3.4).

- (a) `compute_anchored_place` stays on X11, macOS and Windows, where the backend
  knows the place of each window, and SDL slides only what it still has to. On
  Wayland the backend writes no display areas, so the placement keeps the popup on
  its side, and the compositor slides it. A menu at the bottom of a display on
  Wayland then covers its anchor instead of standing above it.
- (b) As (a), and a change to SDL upstream that lets a popup flip on Wayland
  (`FLIP_Y` in the `xdg_positioner`). The wait for SDL is out of the hands of this
  project.
- (c) SDL alone on every platform. Less code here, and the menus behave the same on
  every platform, but no menu stands above its anchor, and on X11 a menu can cover a
  panel.

Recommended: (a), and (b) later if the slide on Wayland disturbs. Step 0.3 checks on
KDE what the compositor does with the positioner.

**Decided: (a)**, 2026-12-02. The probe of step 0.3 confirmed it (§3.7).

**D7. How the tests and the workload get popups.**

The `offscreen` and `dummy` drivers make no popup window (§3.4).

- (a) Under a driver with no popup windows, the backend makes a borderless toplevel
  window at the place of the parent plus the offset, as today. The SDL suite, the
  pixel tests and the precompile workload run as now. A part of the SDL suite runs
  under Xvfb, a virtual X server, with the `x11` driver, and tests the real popup
  windows. CI installs Xvfb for that part.
- (b) The whole SDL suite runs under Xvfb. One path only, but every part needs an X
  server, and the precompile workload still runs under `dummy`.
- (c) The fallback of (a) only. No real popup window is tested by a program.

Recommended: (a). **Decided: (a)**, 2026-12-02.

**D8. What a user loads to get the SDL backend.** Added 2026-12-04. `ProjecturedSDL`
loads itself when a session loads `Projectured` and `SimpleDirectMediaLayer`, and
the backend on SDL 3 does not use `SimpleDirectMediaLayer`.

- (a) `SDL3_jll`: `using Projectured, SDL3_jll` loads the backend, as today.
- (b) No automatic load: a user writes `using ProjecturedSDL`.

**Decided: (a)**, 2026-12-04. The trigger, the extension of
`ProjecturedIntegrations` and the README change with the land, which needs
`SDL3_jll` registered anyway.

**The plan of a Cairo and GLFW backend.** [cairo-glfw-backend.md](cairo-glfw-backend.md)
has not started (its status of 2026-08-12). This plan does not depend on it, and it
does not depend on this plan.

## 5. The steps

**The order.** Steps 0 to 4, then 6 to 8, on the port branch of D3. The branch
lands at parity on X11 and offscreen, with the `x11` driver set (D4). Step 5,
Wayland, follows on `main` right after the land, and the plan stays in
`plan/pending/` until step 5 is done.

### Step 0. Measurements that need no port

1. **Done 2026-12-04, §3.8. The pixels of the offscreen renderer through sdl2-compat.** Run `test_sdl()` with
   `SDL_VIDEODRIVER=offscreen` against the sdl2-compat of Fedora (the preference of
   §3.6). A difference in a pixel test is a difference of SDL 3 that the port meets.
2. **Not needed, §3.8. Fault 1 of §3.6.** Step 0.1 shows H1 in the tests that compare a partial paint
   with a full paint. Only if those tests pass does the owner run the IDE through
   sdl2-compat with the partial render off, for the second suspect.
3. **Done 2026-12-02, §3.7. A popup window on this machine.** A probe of about 100 lines calls the SDL 3 of
   Fedora directly: a toplevel window, a popup menu below a point of it, a submenu of
   the popup, a move of the popup with `SDL_SetWindowPosition`, a popup at the right
   and at the bottom edge of a display. It runs under `wayland` and `x11` on KDE. It
   records where each popup stands, what `SDL_GetWindowPosition` answers, which
   window has the focus, and what the compositor does with a popup that crosses the
   bottom edge.

### Step 1. The libraries

**Drafted 2026-12-04**, in a clone of Yggdrasil beside the checkouts. Yggdrasil takes
one recipe for each pull request and no pull request that waits for another, so the
order is: Wayland_jll 1.24 to 1.26, then SDL3, then SDL3_ttf and SDL3_image. SDL
3.4.22 does not compile its Wayland driver against the headers of Wayland 1.24: its
`wl_fixes` call needs version 2 of the interface, which Wayland 1.26 has (the owner
chose the update over a patch of SDL, 2026-12-04). SDL3 built for x86_64 Linux
and Windows and for most other targets but macOS, which the owner leaves to the CI
of Yggdrasil. On Linux it links X11, Wayland, libdecor and xkbcommon directly, and
the JLL loads ALSA by its name and no plugin of ALSA. The JLL saw both displays under
`x11` and under `wayland` and picked `opengl`, and it loads on Julia 1.6. libdecor
brings Pango and Cairo along. The owner reads each pull request before it is opened.

1. The recipes of D1. Each one turns on, and checks after the build: the drivers
   `x11`, `wayland`, `offscreen` and `dummy`; XRandR, Xinerama, XInput2 and
   libdecor; EGL and GLX; FreeType and HarfBuzz for SDL3_ttf; PNG for SDL3_image.
2. An acceptance probe of the built libraries, run on this machine: the list of video
   drivers, two displays under `x11` and under `wayland`, an accelerated `opengl`
   renderer, a font that SDL3_ttf opens and renders, and a PNG that SDL3_image
   writes.
3. The libraries that SDL 3 opens by name at run time (`libwayland-client.so.0`,
   `libxkbcommon.so.0`, `libdecor-0.so.0`, the X11 libraries) are open before SDL
   initializes video. The `libiconv` fault of 2026-11-27 had this shape.

### Step 2. The bindings

**Done 2026-12-04, on the branch `sdl3-library`.** `ProjecturedSDL3Library` holds the
whole C API of SDL 3.4.22, SDL3_ttf 3.2.2 and SDL3_image 3.4.8, generated with
Clang.jl by `tool/sdl3library/generate.jl`, with the libraries of the system found by
their file names (D1 c). Each of the 137 SDL 3 names of the function map is defined.
`test_sdl3library` compares the size and the field offsets of each of 123 structs
with the layout of clang, with no SDL 3 library loaded. The package binds the whole
API and not only the calls of the backend, so the port needs no list of names. The
branch can land before the port.

A package of generated bindings, by D2. It holds the functions of §5.3, the structs
that the backend reads, and the constants. The name follows
[naming-rules.md](../../documentation/rule/naming-rules.md) and
[package-rules.md](../../documentation/rule/package-rules.md). A test checks the size
and the offsets of `SDL_Event` and of each struct against the header.

### Step 3. The port

**State of 2026-12-04, on the branch `sdl3-port` (on `sdl3-library`).** Parts 1 to 8 are
ported. The SDL suite passes offscreen (the part of window places runs only where the
driver places a window, which the offscreen driver of SDL 3 does not), and its native
windows pass under Xvfb with the driver of X11, with real popup windows. The
application runs from `bin/projectured` under Xvfb, and its menus open as popup
windows. Found on the way, each fixed on the branch:

- H1 is solved by a render scale that the backend keeps itself: the scale of SDL stays
  1, and the draw helpers multiply the coordinates, so a clip stays in device pixels.
- The software renderer of SDL 3 copies a magnified texture through
  `SDL_BlitSurfaceScaled`, which samples and blends a clipped copy otherwise than an
  unclipped one. A text on whole texels gets a texture already magnified to them there.
- SDL_image 3.4 can not load a GIF whose first frame does not fill its screen through
  `IMG_Load`: its single-frame path blits onto a canvas that it never made. The backend
  loads such a GIF as an animation and cuts its first frame out.
- The offscreen driver of SDL 3 moves no window. A move or a resize waits for the window
  system (`SDL_HINT_VIDEO_SYNC_WINDOW_OPERATIONS`), as with SDL 2.

Still open in step 3: the parts outside the SDL suite that drive a window (the frame
guards, the scroll work, the first window), the recorded calls of the SDL packages, and
the check on the desktop of the owner.

On the port branch (D3), `ProjecturedSDL` moves to SDL 3 in place, in this order.
A window or a renderer of SDL 2 can not be handed to SDL 3, so the SDL suite runs
again only when parts 1 to 3 are done. From then on each part ends with its tests
green under `SDL_VIDEODRIVER=offscreen`.

1. Start, quit, hints, timers and the wait for an event. Each test of a result
   changes, because SDL 3 answers `true` on success where SDL 2 answered `0` (H7 of
   the function map). SDL picks Wayland when the compositor offers it (H10), so by D4
   the backend sets the `x11` driver until step 5, which follows the land.
2. Surfaces, textures, the renderer, and the supersample target. The backend sets the
   blend mode and the scale mode of each texture that it makes, because SDL 3 blends
   a target and filters each texture linearly by default (H2, H4). It flushes the
   renderer before it reads a surface, because the software renderer of SDL 3
   batches (H3). It asks for vsync with a property (H12).
3. The clip under a scale. SDL 3 keeps a clip in the units of the scale and moves it
   with each change of the scale (H1). The backend sets each clip at scale 1 today, so
   `_render_viewport!`, `_paint_dirty_rects!` and `_make_texel_rect` get a new design
   for the clip, and the partial paint tests compare its pixels with a full paint.
4. Text through SDL3_ttf, at the same pixels as today.
5. Events and input: each window event is an event type of its own, the timestamps
   are nanoseconds, and the offsets of `SdlHeldFrames.jl` change (H5). Synthetic
   events of the workload and the tests (H6), text input for each window (H8), the
   mouse with float coordinates (H14), the wheel.
6. Windows and displays: the density from SDL (`SDL_GetWindowPixelDensity`,
   `SDL_GetWindowDisplayScale`) in place of the probes of §1.1 item 2 (H9), the
   display areas from `SDL_GetDisplayUsableBounds`, and the window handles from the
   properties of a window in place of `SDL_GetWindowWMInfo`.
7. Cursors, the opening of a URL, and the vertices of a shape with float colours
   (H15).
8. The held frames, the workload, and the offscreen renderer that `ProjecturedVideo`
   uses.

§5.3 lists each function with its SDL 3 form. §8 lists the changes that compile and
run but do the wrong thing.

### Step 4. A popup has a parent

1. `WindowDocument` gets a parent: the id of the window that the popup belongs to,
   or `nothing` for a toplevel window. `_open_popup_window` writes the id of the
   window whose content opened the popup. A submenu has the menu as its parent. The
   web, console and video backends ignore the field.
2. The backend makes a window with a parent through `SDL_CreatePopupWindow`, at the
   place of the window minus the place of the parent. The place of a popup window
   moves with `SDL_SetWindowPosition` in the frame of the parent (§3.7 confirms
   this). A popup whose parent changes is destroyed and made again.
3. A tooltip is a popup window with `SDL_WINDOW_TOOLTIP`. A menu and a dropdown list
   are popup windows with `SDL_WINDOW_POPUP_MENU`, and with
   `SDL_WINDOW_NOT_FOCUSABLE` by D5.
4. The switch of a menu along the bar moves and resizes the one popup window, as
   today, because its parent stays the same.
5. The offset is in the window units of the parent: pixels on X11 and Windows,
   points on Wayland and macOS. A submenu adds the offsets of its parents.
6. SDL destroys the popup windows of a window that it destroys. The backend closes
   the popup windows of a window before the window, or forgets their records when
   it closes the parent, so it never destroys a window twice.
7. Under `x11` SDL shows each new popup window, hides it and shows it again (§3.7).
   The list of §6 watches for a flash when a menu opens.
8. Under `wayland` SDL moves an offset that lies outside the parent to the edge of
   the parent (§3.7). A popup that the placement puts past the edge of its parent,
   such as a submenu at the right of a menu that ends at the right of the window,
   stands at that edge, so step 5 checks the submenus near the edges of a window.

### Step 5. Wayland

1. **No place on the screen.** A Wayland client does not know the place of its
   window. `_adopt_native_position!` adopts no place on Wayland, the placement of a
   window that the person moved is not stored, and a dialog is centered on its
   parent by the compositor. The pointer move that the backend queues after a frame
   uses the place of the pointer in its window, not `SDL_GetGlobalMouseState`.
2. **The buffer age.** `_back_buffer_age` reads the current EGL surface. Step 5
   checks that it is the surface of SDL, with the trace of 2026-11-30 (age and copy
   for each frame), or makes each copy full on Wayland.
3. **Fractional scale.** Each window has `SDL_WINDOW_HIGH_PIXEL_DENSITY`, and the
   backend follows `SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED` and
   `SDL_EVENT_WINDOW_DISPLAY_SCALE_CHANGED`.
4. **Decorations.** On GNOME a Wayland window draws its own frame, through libdecor.
   Step 1 ships libdecor, and the list of §6 checks the frame on GNOME.

### Step 6. Remove SDL 2

On the port branch, the workarounds of §3.3, the sdl2-specific stand-ins of the
builder, and the dependencies on `SDL2_jll`, `SDL2_ttf_jll`, `SDL2_image_jll` and
`SimpleDirectMediaLayer` go. The table of package-rules.md and
`test_package_graph()` follow. After step 8 the branch lands, after a run of all
the parts, in this repository and in omnet-julia.

### Step 7. The binary

`juliac --trim` builds `omnet_ide` with SDL 3, by the trimming guide of omnet-julia
(`documentation/guide/trimming-guide.md` there). The builder keeps
the libraries of step 1.3 in the binary. `test_build` passes, and the binary runs on
the machines of §6.

### Step 8. The documents

[sdl.md](../../documentation/package/backend/sdl/sdl.md) says SDL 3, the popup
window, the displays and the density. The guides that name SDL 2 follow.

## 5.3 Each function and its SDL 3 form

[the-sdl-backend-runs-on-sdl-3-function-map.md](the-sdl-backend-runs-on-sdl-3-function-map.md)
maps each call. The backend has 353 call sites: 284 calls of a function and 69
constructors of a struct.

| Kind | Calls |
| --- | --- |
| The same call works | 122 |
| A rename | 87 |
| A change of signature or meaning | 65 |
| No direct equivalent | 10 |

Besides the calls: about 45 reads of event fields, 10 byte offsets in
`SdlHeldFrames.jl`, 6 literal event codes, 14 constants of window flags and cursors,
the offsets of `SDL_SysWMinfo`, and the method swap on macOS.

## 6. Who checks what

| Platform | How |
| --- | --- |
| Linux, offscreen | CI, the SDL suite and the reference screenshots |
| Linux, KDE on Wayland and on X11 | the owner, on this machine, by the list below |
| Linux, GNOME on Wayland | a person with GNOME, or a virtual machine; not yet named |
| macOS | a person with a Mac; not yet named. The Cocoa path of §3.3 changes |
| Windows | a person with Windows; not yet named |

The list for a platform: start the IDE; open, switch and close each menu of the bar
with the pointer and with the keys; open a context menu, a dropdown list and a
tooltip near each edge of a display and on a second display; resize the window; move
it to a display with another scale; type text, also with an input method; check the
text for blur at a fractional scale.

## 7. What SDL 3 makes possible after the port

Not part of this plan. Each one is a plan of its own if the owner wants it.

- The text engine of SDL3_ttf, with HarfBuzz shaping, in place of the glyph code of
  the backend.
- The file dialog of the system (`SDL_ShowOpenFileDialog`), through the desktop
  portal on Linux.
- `SDL_GetSystemTheme` for a part of the system colours.
- The clipboard by MIME type.
- A menu that takes the focus (D5 b). The owner wants it after the port.

## 8. Risks

**The changes that compile and run but do the wrong thing.** The function map lists
16 (H1 to H16). The ones with the largest reach:

- **H1, the clip under a scale.** Content of a viewport or of a dirty rectangle away
  from the origin is clipped away with no error. A probe confirmed it.
- **H7, `true` on success.** With the tests of SDL 2, no glyph has metrics, so no text
  draws, and no display area is read. A `ccall` that declares `Cint` for a C `bool`
  reads bytes that the call did not write.
- **H5 and H6, the events.** With the codes and offsets of SDL 2, the window events
  and the display events are dropped, and Stop, Quit and Escape are not seen during a
  held frame.
- **H2 to H4, the offscreen defaults.** With no flush, `write_image` writes a blank or
  a partial picture. A probe confirmed the batching, the blend of a target and the
  linear filter.
- **H8, text input.** With no call for each window, typing does nothing.

A test of the SDL suite fails for each of these but H8: the tests push text events into the queue, which needs no text input. The list of §6 checks typing.

**Other risks.**

- SDL 2 and SDL 3 export many functions with the same names. The probe of the
  function map loaded both in one process and called each through its own library.
  The backend never loads both (D3 b), but a probe of the port that compares the two
  does, and calls each through its own library.
- The wait for the recipes of D1 (a) has no known length. The work of steps 1 to 3
  uses the libraries of the system meanwhile (D1 c).
- The port branch lives long (D3 b), and `main` moves under it. It rebases on
  `main` at each step, and the parts that `main` changes in the backend are ported
  again.
- GNOME, macOS and Windows have no person that checks them yet (§6).
- The function map marks five behaviours that only a run can show: the size of a
  colour cursor on Wayland and macOS, glyph placement against SDL2_ttf, the buffer
  age after a flush, the thread rules of SDL 3 for the offscreen render, and how far
  the reference pictures differ.

## 9. What this plan replaces

- The tentative plan "The SDL backend runs natively on Wayland" goes: its facts and
  its idea are §3.6 and steps 4 and 5 here.
- `_read_x11_monitors` and `_set_x11_window_background!` on the branch `ta` are
  stopgaps until step 6.
