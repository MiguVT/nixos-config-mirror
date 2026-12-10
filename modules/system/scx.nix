{ pkgs, ... }:

{
  # scx_bpfland as the system-wide scheduler (sched_ext).
  #
  # Why: this machine's workload is mixed-interactive (VR compositor + game,
  # OBS encode, EasyEffects, browser/Electron), not throughput/locality heavy.
  # bpfland is an EEVDF-style scheduler with a queue per CPU, virtual-time
  # borrowing and requests sized by the task's CPU burst, plus LLC-tier-aware
  # placement. Tasks that run in short bursts preempt long-running ones, which
  # is the behaviour you want when a compositor must wake every 11ms.
  #
  # Cosmos stays configured as an alternative (locality-first, good for
  # cache-heavy general use). Its useful latency knob in 1.1.8 is
  # --time-preemption; -d/--no-deferred-wakeup is marked DEPRECATED upstream,
  # and the loader's stock Gaming/LowLatency presets only touch -s/-m/-w.
  #
  # LAVD is the specialist for latency-critical sessions (VR, competitive
  # games): it targets latency spikes and 1% lows.
  #
  # Note: sched_ext handles SCHED_OTHER/EXT only. PipeWire audio threads are
  # SCHED_RR/FIFO and bypass it entirely, so no scheduler affects audio.
  #
  # Runtime switching requires admin auth:
  #   sudo scxctl switch -s scx_lavd -m gaming
  #   sudo scxctl restore
  services.scx-loader = {
    enable = true;
    schedsPackages = [ pkgs.scx.rustscheds ];

    config = {
      default_sched = "scx_bpfland";
      default_mode = "Auto";

      scheds.scx_bpfland = {
        auto_mode = [ ];
        # Shorter slice: preempt sooner, at a small throughput cost.
        gaming_mode = [
          "-s"
          "800"
        ];
        lowlatency_mode = [
          "-s"
          "500"
        ];
        powersave_mode = [
          "-s"
          "20000"
        ];
      };

      scheds.scx_lavd = {
        auto_mode = [ "--autopilot" ];
        gaming_mode = [ "--performance" ];
        lowlatency_mode = [ "--performance" ];
        powersave_mode = [ "--powersave" ];
      };

      # Alternative: locality-first. --time-preemption is what makes it
      # latency-viable; -c 75 turns on the per-CPU local queues (default -c 0
      # is documented as pure deadline mode).
      scheds.scx_cosmos = {
        auto_mode = [
          "-c"
          "75"
          "--time-preemption"
        ];
        gaming_mode = [
          "-c"
          "75"
          "-s"
          "700"
          "--time-preemption"
        ];
        lowlatency_mode = [
          "-c"
          "75"
          "-s"
          "500"
          "--time-preemption"
        ];
      };
    };
  };
}
