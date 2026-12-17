# iDRAC Fan Control

A Go controller for Dell PowerEdge fans, using `ipmitool` locally or over
iDRAC's IPMI LAN interface. It includes automatic PID control, thermal
failsafes, and an optional dashboard.

**Cooling changes can damage hardware.** Validate CPU, GPU, drive, and PCIe
temperatures under load. The default fan speeds and temperature thresholds are
not detected hardware limits and are not guaranteed safe for your server.
Keep an independent way to restore cooling.

## Compatibility

Fan writes use Dell-specific IPMI raw commands; this is not a generic BMC
controller. iDRAC 6, 7 and 8 generally support them. On iDRAC 9 they are
confirmed through firmware 3.30.30.30 and removed from 3.34.34.34 onward;
the intervening versions are unconfirmed. iDRAC 10 and blade/enclosure-managed
fans do not support these commands. Firmware and server configuration matter:
verify on your hardware. LAN fan control requires an iDRAC administrator
account and IPMI over LAN enabled.

## Run

To build locally:

```sh
docker build -t idrac-fanctl:local .
```

Development images are published as `ghcr.io/mstrhakr/idrac-fanctl:dev`
after successful main-branch CI. The `sha-<full commit SHA>` tag identifies
the corresponding source revision. Dev images are not stable releases.
SHA tags are immutable: rerunning CI for the same commit can fail to publish
if rebuilding produces a different image. A new commit produces a new SHA tag.

If this project is useful, you can [sponsor its development](https://github.com/sponsors/mstrhakr).

For local IPMI, ensure the host has an IPMI device and start in read-only
monitoring mode:

```sh
docker run --rm --name idrac-fanctl \
  --device /dev/ipmi0:/dev/ipmi0 \
  -e IDRAC_HOST=local \
  -e MONITORING_ONLY_MODE=true \
  idrac-fanctl:local
```

For LAN access, use a protected environment file containing `IDRAC_HOST`,
`IDRAC_USERNAME`, `IDRAC_PASSWORD`, and `MONITORING_ONLY_MODE=true`, then run:

```sh
docker run --rm --name idrac-fanctl --env-file ./idrac.env idrac-fanctl:local
```

When ready to control fans, remove monitoring-only mode and use an appropriate
restart policy, such as `--restart unless-stopped` without `--rm`. If the
controller exits while IPMI is unreachable, even the safety command may fail;
the last fan duty can remain active without supervision.

## Safety and configuration

Configuration is by environment variables. Booleans must be lowercase `true`
or `false`. Invalid settings stop startup. The following are the principal
options; the dashboard settings screen lists the supported tuning options.

| Variable | Meaning and default |
| --- | --- |
| `IDRAC_HOST` | `local` by default; otherwise the iDRAC address. |
| `IDRAC_USERNAME`, `IDRAC_PASSWORD` | Required for LAN mode. |
| `MONITORING_ONLY_MODE` | Default `false`. When `true`, sends no fan commands, including during critical temperatures and shutdown. |
| `FAN_PROFILE` | `balanced` by default; also `quiet`, `performance`, or `manual`. Explicit tuning options override profile settings. |
| `AUTO_MODE` | Automatic PID control; enabled by default except for the `manual` profile. Set `false` for static duty. |
| `FAN_SPEED` | Static duty, default 10%; decimal `0..100` or hex `0x00..0x64`. |
| `AUTO_MODE_FAN_SPEED_MIN`, `AUTO_MODE_FAN_SPEED_MAX` | Automatic duty bounds; defaults 10% and 100%. |
| `CPU_TEMPERATURE_THRESHOLD` | Normal threshold: quiet 75, balanced 70, performance 65, manual 60 °C. Explicit `auto` means 60 °C, not hardware detection. |
| `CPU_CRITICAL_TEMPERATURE` | Defaults to the normal threshold plus 10 °C, capped at 125 °C. |
| `GPU_TEMPERATURE_SOURCE` | Default `disabled`; `nvidia-smi` needs the executable and GPU access inside the container. |
| `GPU_TEMPERATURE_THRESHOLD`, `GPU_CRITICAL_TEMPERATURE` | Default 80 °C and 90 °C. A failed GPU query is omitted; verify telemetry independently. |
| `CHECK_INTERVAL` | Positive whole seconds or duration such as `5s`. Unset: auto-select using IPMI latency, with a 5-second baseline. |
| `LOG_INTERVAL` | Summary interval; default five checks, capped at 30 seconds. |
| `IPMI_COMMAND_TIMEOUT` | Per-command timeout, default `10s`, maximum `5m`. |
| `MAXIMUM_IPMI_UNREACHABLE_DURATION` | Failed-read escalation, default `60s`; an explicitly empty value disables it. |
| `MAXIMUM_CONSECUTIVE_IPMI_FAILURES` | Optional positive failure count overriding the duration-based count. |
| `VERBOSE_CYCLE_LOGGING` | Log every sample instead of summaries; default `false`. |

Critical raw CPU or monitored GPU temperatures immediately request 100% fan
duty, bypassing normal limits, except in monitoring-only mode. Normal and
critical thresholds must be chosen below your hardware's actual limits.
The controller attempts to set fans to 100% on SIGTERM, SIGINT, fatal error,
or panic; that attempt can fail. A forced kill or power loss cannot run it.
Use short polling intervals for active control.

Legacy third-party PCIe cooling flags are accepted for compatibility but have
no effect. `CPU_TEMPERATURE_SOURCE` is not implemented; CPU temperatures
come from IPMI. Automatic tuning includes PID gains, ramp rates, smoothing,
and adaptive floors; see the settings screen or `cmd/controller/config.go`.

## Dashboard

Set `ENABLE_DASHBOARD=true` and publish the port only on a trusted network,
for example `-p 127.0.0.1:8080:8080`. The default listener is `:8080`;
override with `DASHBOARD_LISTEN_ADDRESS`. **The dashboard has no
authentication** and can change controller settings.

Dashboard changes override environment settings and are saved by default to
`/app/controller-settings.json`. To persist changes across container
recreation, mount a writable directory and set `CONTROLLER_SETTINGS_FILE` to
a path inside it. The file can contain an iDRAC password; restrict access.
Connection and listener changes require a restart. `DASHBOARD_SAMPLE_LIMIT`
defaults to 300 and accepts 30–5000 samples.

## Development

Go 1.27.4 or newer, Make, and a C compiler for the race detector are needed:

```sh
make check            # race-enabled tests, vet, format check, build
make build            # bin/idrac-fanctl
make check-container  # container build
npm ci --ignore-scripts && node --test scripts/release.test.mjs
```

Go tests do not require iDRAC hardware. Hardware validation is still necessary
before relying on fan control. The runtime image installs `ipmitool`; it
does not include `nvidia-smi` or GPU drivers.

The GitHub setup script is adapted from the Go template. Preview changes with
`node scripts/setup-github.mjs --repo mstrhakr/idrac-fanctl`; applying it requires
repository admin access. Dev publishing is controlled by the `PUBLISH_CONTAINER`
Actions variable. Release automation also requires `RELEASES_ENABLED=true` and
`RELEASE_APPROVAL_CONFIGURED=true`. Stable releases use Release Please pull
requests and the approval-protected `release` environment. Beta and RC releases
are manually dispatched with a main-history commit and use the `prerelease`
environment. Releases publish a versioned container and provenance, not binary
downloads. Version tags must not be overwritten; a different rebuild of an
existing tag is rejected. Release Please creates a draft release before
approval; publication of the stable image and release requires approval.
To retry a stable draft, manually dispatch the release workflow with channel
`normal`, its exact tag, original full commit SHA, and the original release
workflow run ID. The retry reuses and checks the original image artifact.

## License

MIT; see [LICENSE](LICENSE).
