# Dock `scrollOffset` binding loop — GPU repaint storm investigation — 2026-12-30

Report from `omarchy-dell` (Intel iGPU, niri + clavis `personal`). Symptom: GPU
render engine pinned at ~90-95% busy with the desktop visually idle, qs at
~25% CPU, GPU frequency locked at ~730MHz and rc6 residency near zero.

## Summary

`Modules/Dock/DockSurface.qml` declared `scrollOffset` as a binding over
`icons.contentX`. `contentX` is rewritten by `scrollBy(0)` from
`onContentWidthChanged`, and `contentWidth` is bound to `root.layout.length`,
which depends on `scrollOffset` through `pointerInBase`. Once seeded, the
cycle ran self-sustained: every iteration invalidated `scrollOffset`, QML
logged `Binding loop detected` ~24 times per second, marked full-surface
damage on each pass and repainted at frame rate (~1200 DRM ioctls/s).

Fixed on `personal` by making `scrollOffset` an imperative property updated
through `Connections`, and by making `scrollBy` write `contentX`/`contentY`
only when the clamped target actually differs. The same buggy binding exists
on `personal-classic`; the fix is ported there separately.

## Evidence

### qs log (running instance)

```
WARN scene: QML DockSurface at @Modules/Dock/DockHost.qml[11:9]:
Binding loop detected for property "scrollOffset":
qs:@/qs/Modules/Dock/DockSurface.qml:77:5
```

~24 warnings/s sustained for the whole session lifetime. Log files live at
`/run/user/1001/quickshell/by-id/*/log.qslog`; `qs -c clavis log` follows the
running instance. Earlier instances of the same day had zero warnings — the
loop was seeded in the session started after the `cmake --install` redeploy,
most likely when `rf-perf-mode` wrote `animations off` to the niri config and
toggled `NiriAnimationTargets.enabled` mid-startup.

### Syscall profile (`sudo strace -f -c -p <qs pid>`)

Critical detail: `strace -p` only follows the main thread and reported ~8
ioctls/s — misleading. With `-f` (all 60+ threads): ~1200 ioctls/s, ~3000
futex/s, ~550 eventfd writes/s.

### Wayland traffic

`strace -f -e trace=write,sendmsg` shows both QSG render threads submitting
per frame on fd 9 (the Wayland socket), two surfaces:

```
sendmsg(9, ... "\336\0\0\0\1\0\24\0" ... 0x7fffffff 0x7fffffff ...
          "\336\0\0\0\6\0\10\0" ...)
```

Decoded: `wl_surface.damage_buffer(x=0, y=0, w=INT32_MAX, h=INT32_MAX)` +
`wl_surface.commit` — full-surface damage plus commit every frame.

### Per-client GPU time

`drm-engine-render` nanoseconds in `/proc/<pid>/fdinfo/*`, sampled twice 5s
apart. niri consumed ~109-654% engine-time/s (recompositing the damage), qs
~74-230%. The fdinfo counter sums per-fd and can double-count a client-id,
so treat absolute values as inflated — the ranking is valid. `intel_gpu_top`
in text mode (`-J` JSON output is broken on this igt build) reported RCS
~64-92% busy, GPU freq ~650-733MHz, rc6 ~5-9%.

## Dead ends and what they ruled out

- **PerfMode-guarded animators** (liquid waves, marquees, parallax): toggling
  `perf-mode on/off` did not change the ioctl rate. Ruled out.
- **Dock folder pins** (`/zt`, `~/Downloads`, `display: stack`): each loop
  iteration re-evaluated `DesktopFiles.info()` and `FolderSortModel` —
  ~500 reads/s of `~/.config/user-dirs.dirs` (QStandardPaths preamble),
  ~410 stats/s on `/etc/localtime`. Removing the pins killed the stat storm
  but not the repaint storm: they were a *symptom* of the binding loop, not
  an independent bug. Pins were restored afterwards with no ill effect.
- **bar.enabled / dock.enabled**: hot-reload via `config.json` / `dock.json`
  did not stop the damage.
- **frameAnimation / Canvas / ShaderEffect audit**: `DockSurface`'s
  FrameAnimation only runs during file drags; not it.
- **A second transient driver in Keystone**: after the binding-loop fix,
  ~113 submits/s persisted. `keystone.enabled=false` collapsed ioctls
  6059→320 per 5s; re-enabling it did **not** re-seed the storm. It was a
  stuck per-frame damage state (likely a morph/shader queued during the
  chaos), not a designed always-on animator. If it recurs, it is a separate
  latent bug worth its own investigation.

## Root cause

```qml
// DockSurface.qml (before)
readonly property real scrollOffset: horizontal
        ? icons.contentX - icons.originX
        : icons.contentY - icons.originY;

Flickable {
    id: icons
    contentWidth: root.horizontal ? root.layout.length : width
    onContentWidthChanged: root.scrollBy(0)   // writes icons.contentX
}
```

Cycle: `contentX` change → `scrollOffset` invalidated → `pointerInBase`
re-evaluates → `layout` recomputes → `contentWidth` changes →
`onContentWidthChanged` → `scrollBy(0)` clamps and *writes* `contentX` →
`scrollOffset` invalidated again. QML detects the re-entrant invalidation
(`Binding loop detected`), returns a stale value, and the inconsistent
intermediate state keeps the values oscillating instead of converging — so
the cycle never terminates and each pass emits item `update()` damage.

Upstream `codex/hyprland` does not have this problem because it deleted the
entire `NiriAnimationTargets` block and the dock scroll machinery differs;
that removal could not be backported directly because `personal` keeps the
niri minimize-animation feature that consumes it.

## Fix

`personal` commit `84218a5`:

1. `scrollOffset` became a plain property updated imperatively by
   `syncScrollOffset()`, wired through `Connections` to `icons`
   `onContentXChanged`/`onContentYChanged`/`onOriginXChanged`/
   `onOriginYChanged`, plus `Component.onCompleted` for the initial value.
   An imperative snapshot cannot re-enter mid-evaluation, so the binding
   loop detection — and the oscillation it fed — is gone.
2. `scrollBy()` only assigns `contentX`/`contentY` when the clamped target
   differs, so `scrollBy(0)` on `contentWidthChanged` no longer writes a
   no-op value that would re-feed the cascade.

## Verification

- `qs -c clavis log`: scrollOffset warnings 118 total → +0 per 5s after
  reload.
- `strace -f`: ioctls ~1200/s → ~30-400/s (residual = normal desktop
  bookkeeping and the user's own activity).
- `intel_gpu_top`: RCS ~92% → ~19-30%, freq 733MHz → ~220MHz, rc6 ~5% →
  ~40-56%.
- `scripts/dev/check.sh`: passed (changed scope), 11 advisory warnings, all
  pre-existing (untyped members).

## Residual findings (not addressed here)

- `Services/UiPreferences.qml` polls `gsettings get color-scheme` every 5s
  and each poll spawns a ~12-process chain (gsettings + matugen `list` +
  jq + dirname). Minor CPU churn; a file watch on the gsettings/dconf
  backend would be the structural fix.
- ~9 infinite animators remain without a `PerfMode` guard
  (`MeteoIcon` Lottie, `CookieBody`, recording visuals,
  `MaterialLoadingIndicator`, `WeatherCurrent`, `NetworkContent`). They only
  matter while their surfaces are mapped; none was the driver here.
- The Keystone transient described above.
