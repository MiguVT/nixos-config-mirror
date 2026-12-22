{ ... }:

{
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # EasyEffects (DeepFilterNet) must finish inside one graph cycle. PipeWire
    # otherwise renegotiates the quantum when clients ask for different
    # latencies, and every renegotiation can glitch the chain. Pin it.
    # 512 frames @48kHz = 10.7ms per buffer hop. The mic path crosses several
    # hops (Wave 3 -> EasyEffects Source -> app), so the old 1024 (21.3ms) added
    # ~200ms once Bluetooth LDAC output was involved. 256/512/1024 were all
    # measured clean with 32 busy loops + a transient-heavy signal; 512 keeps
    # half the latency with margin. Go to 256 for another ~5ms per hop, or 2048
    # only if a stutter ever appears.
    extraConfig.pipewire."10-clock" = {
      "context.properties" = {
        "default.clock.quantum" = 512;
        "default.clock.min-quantum" = 512;
        "default.clock.max-quantum" = 512;
      };
    };

    # The graph is pinned to 48kHz, so every 44.1kHz source is resampled.
    # PipeWire's default quality is 4/14, which is audible as slight aliasing
    # on music. 10 is near-transparent and costs almost nothing on a 5950X.
    # Keys must be literal dotted names: the config writer nests plain attrs.
    extraConfig.client."10-resample"."stream.properties"."resample.quality" = 10;
    extraConfig.pipewire-pulse."10-resample"."stream.properties"."resample.quality" = 10;

    wireplumber.extraConfig = {
      "10-disable-headset-profile-switch" = {
        "wireplumber.settings" = {
          # Prevents switching to terrible-sounding mono mode when games/Discord start
          "bluetooth.autoswitch-to-headset-profile" = false;
        };
      };

      # Keep Bluetooth sinks out of the 5s idle-suspend: resuming costs a
      # renegotiation (pop + clipped first second) on every track/notification.
      "20-bluetooth-nodes" = {
        "monitor.bluez.rules" = [
          {
            matches = [ { "node.name" = "~bluez_output.*"; } ];
            actions.update-props."session.suspend-timeout-seconds" = 0;
          }
        ];
      };
    };
  };
}
