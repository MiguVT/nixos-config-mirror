{
  config,
  pkgs,
  inputs,
  ...
}:
let
  # Shared between the session environment and the systemd service, which does
  # not inherit `environment.sessionVariables`.
  aiModelsPath = "/mnt/data/llamasrv/Models";

  llamaCppCuda = pkgs.llama-cpp.override { cudaSupport = true; };

  # Moodle MCP server — exposes Moodle Web Services over stdio to MCP clients.
  # Upstream: https://github.com/G36maid/moodle-mcp (no flake; built from source)
  moodleMcp = pkgs.rustPlatform.buildRustPackage rec {
    pname = "moodle-mcp";
    version = "0.2.1";
    src = pkgs.fetchFromGitHub {
      owner = "G36maid";
      repo = "moodle-mcp";
      rev = "v${version}";
      sha256 = "1lhnr221z2ld20j790lb20zyq9h04nmc5kmkr48jwnrsbsnfsqdg";
    };
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.openssl ];
    cargoHash = "sha256-zIyZM5IiHu95/Wmo3VSwVyF3fRIcXkCMCwsU9aRO9n4=";
    # nixpkgs' cargo-setup-hook forces AWS_LC_SYS_USE_SYSTEM=1 (system AWS-LC),
    # which isn't available in the sandbox. Opt out so aws-lc-sys builds from
    # source.
    dontCargoUseSystemLibs = true;
    # Test suite requires system CA certs + network access; skip in sandbox.
    doCheck = false;
  };

  # Thunderbird MCP bridge — Node stdio<->HTTP proxy for the Thunderbird add-on.
  # Upstream: https://github.com/TKasperczyk/thunderbird-mcp (no flake; no runtime deps)
  thunderbirdMcp = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "thunderbird-mcp";
    version = "0.10.0";
    src = pkgs.fetchFromGitHub {
      owner = "TKasperczyk";
      repo = "thunderbird-mcp";
      rev = "v${version}";
      hash = "sha256-FD2LIjexc8/qOlfX6fL/3/HWf0kdjx+gNug6WBW9unw=";
    };
    installPhase = ''
      mkdir -p $out/lib/thunderbird-mcp
      cp mcp-bridge.cjs package.json $out/lib/thunderbird-mcp/
    '';
  };

  # Match the engine version and Linux x86_64 checksum shipped with the
  # pinned official OpenCode skill. The launcher uses this immutable binary
  # rather than downloading into ~/.impeccable at first invocation.
  impeccableEngine = pkgs.stdenvNoCC.mkDerivation {
    pname = "impeccable-engine";
    version = "0.1.31";
    src = pkgs.fetchurl {
      url = "https://github.com/pbakaus/impeccable/releases/download/engine-v0.1.31/impeccable-linux-x64";
      hash = "sha256-AcZChisOUFJ3u4gQsadKrMQrKzjrJLxpvAvPMkCJvnc=";
    };
    dontUnpack = true;
    installPhase = ''
      install -Dm755 "$src" "$out/bin/impeccable"
    '';
  };
in
{
  environment.systemPackages = [
    llamaCppCuda
    pkgs.opencode
    moodleMcp
  ];

  environment.sessionVariables = {
    AI_MODELS_PATH = aiModelsPath;
  };

  # LAN clients reach this through the router; the host firewall must allow it.
  networking.firewall.allowedTCPPorts = [
    8001 # llama-server
  ];

  # Systemd daemon running llama-server in the background
  systemd.services.llama-server = {
    description = "Llama.cpp OpenAI-Compatible Server for Qwen3.8-27B";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    # Not enabled: start manually with `systemctl start llama-server`.
    # The model cache lives on /mnt/data; do not start before it is mounted.
    unitConfig.RequiresMountsFor = aiModelsPath;
    # System units do not inherit `environment.sessionVariables`. llama.cpp
    # resolves `-hf` downloads from LLAMA_CACHE (default: ~/.cache/llama.cpp).
    environment = {
      LLAMA_CACHE = aiModelsPath;
    };
    serviceConfig = {
      User = "miguvt";
      Group = "users";
      Restart = "always";
      RestartSec = "5s";
      # Grants the service access to CUDA devices
      SupplementaryGroups = [
        "video"
        "render"
      ];
      # Fail closed instead of starting an unauthenticated server.
      ExecStartPre = "${pkgs.coreutils}/bin/test -s ${config.sops.secrets."llama_key".path}";
      ExecStart = ''
        ${llamaCppCuda}/bin/llama-server \
          -hf unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_XL \
          --alias "qwen3.8-27b" \
          --ctx-size 65536 \
          --image-min-tokens 1024 \
          --fit on --fit-target 768 \
          --flash-attn on \
          --cache-type-k q4_0 --cache-type-v q4_0 \
          --batch-size 4096 --ubatch-size 512 \
          --spec-type draft-mtp --spec-draft-n-max 3 --spec-draft-p-min 0.75 \
          --no-reasoning-preserve \
          --jinja \
          --parallel 1 \
          --api-key-file ${config.sops.secrets."llama_key".path} \
          --host 0.0.0.0 --port 8001
      '';
    };
  };

  home-manager.users.miguvt = {
    # Official OpenCode integration, kept in the upstream directory layout
    # so its references and scripts resolve relative to SKILL.md.
    xdg.configFile."opencode/skills/impeccable".source =
      "${inputs.impeccable}/.opencode/skills/impeccable";
    xdg.configFile."opencode/commands/impeccable.md".source =
      "${inputs.impeccable}/.opencode/commands/impeccable.md";
    home.sessionVariables.IMPECCABLE_BIN = "${impeccableEngine}/bin/impeccable";

    xdg.configFile."opencode/opencode.json" = {
      source = (pkgs.formats.json { }).generate "opencode.json" {
        "$schema" = "https://opencode.ai/config.json";

        # Default model: OpenCode Go DeepSeek V4.1 Flash (cheap, cached input).
        # The root default does not retain a variant; every selectable agent
        # pins its own effort instead. The local llama server stays available
        # for offline/private work but is no longer on any default path.
        "model" = "opencode-go/deepseek-v4.1-flash";

        # Cap tool output kept in context (truncated output is still
        # retrievable via targeted follow-up reads). Reduces paid input
        # tokens and context pressure on smaller-context models.
        "tool_output" = {
          "max_lines" = 600;
          "max_bytes" = 49152;
        };

        # Explicit compaction: retains recent task state, frees ~15% of the
        # context window before auto-compaction triggers.
        "compaction" = {
          "auto" = true;
          "keep" = {
            "tokens" = 12000;
          };
          "buffer" = "15%";
        };
        # Cost policy: paid work runs on the Go subscription at the lowest
        # useful reasoning effort; free Console promos cover read-only work.
        # Output tokens dominate the bill (4x input on DeepSeek Flash), so
        # effort level is the main lever, not prompt size: the stable
        # instructions are cache reads at $0.003/M. Escalate a single session
        # with #high/#max only when a task actually needs it.
        "agents" = {
          # Titles are trivial: cheapest paid model with reasoning off. The
          # only free ID with #none (opencode/hy4-flash-free) is disabled in
          # this workspace, so this stays on the paid tier.
          "title" = {
            "model" = "opencode-go/hy4-flash#none";
          };
          # Built-in primaries stay cheap when a session does not pin a model.
          "build" = {
            "model" = "opencode-go/deepseek-v4.1-flash#low";
          };
          "plan" = {
            "model" = "opencode-go/deepseek-v4.1-flash#low";
          };
          # Workers: high-volume and mechanical, so the lowest effort.
          "general" = {
            "model" = "opencode-go/deepseek-v4.1-flash#low";
          };
          # Explore is read-only and input-heavy, so the free ZDR twin costs
          # nothing on either meter. Promo fallback: the paid 1M-context
          # opencode-go/deepseek-v4.1-flash#low (free is 200k; use paid for
          # tasks above ~150k context).
          "explore" = {
            "model" = "opencode/deepseek-v4.1-flash-free#low";
          };
        };

        # NixOS-managed binary: do not let it self-update.
        "update" = "disable";

        "providers" = {
          "local-llama" = {
            "name" = "Local Llama Server";
            "package" = "@opencode/ai/providers/openai-compatible";
            "settings" = {
              "baseURL" = "http://127.0.0.1:8001/v1";
              # Read at runtime; the key is never copied into the Nix store.
              "apiKey" = "{file:${config.sops.secrets."llama_key".path}}";
            };
            "models" = {
              # 1. Thinking Mode (Medium effort, Temp 1.0, Top-P 0.95)
              "qwen3.8-27b" = {
                "name" = "Qwen 3.8 27B (Thinking)";
                "limit" = {
                  "context" = 65536;
                  "output" = 8192;
                };
                "capabilities" = {
                  "tools" = true;
                  "reasoning" = {
                    "supported" = true;
                    "effort" = [
                      "none"
                      "low"
                      "medium"
                      "high"
                      "xhigh"
                    ];
                  };
                };
                "settings" = {
                  "reasoningEffort" = "medium";
                };
                "body" = {
                  "temperature" = 1.0;
                  "top_p" = 0.95;
                  "top_k" = 20;
                  "min_p" = 0.0;
                };
              };

              # 2. Instruct / Fast Mode (Reasoning disabled, Temp 0.7, Presence Penalty 1.5)
              "qwen3.8-27b-fast" = {
                "name" = "Qwen 3.8 27B (Instruct / Fast)";
                "modelID" = "qwen3.8-27b"; # Points to the same llama-server model alias
                "limit" = {
                  "context" = 65536;
                  "output" = 8192;
                };
                "capabilities" = {
                  "tools" = true;
                  "reasoning" = {
                    "supported" = false;
                  };
                };
                "settings" = {
                  "reasoningEffort" = "none";
                };
                "body" = {
                  "temperature" = 0.7;
                  "top_p" = 0.80;
                  "presence_penalty" = 1.5;
                };
              };
            };
          };
        };

        "mcp" = {
          "servers" = {
            "thunderbird" = {
              "type" = "local";
              # Disabled: its tool schemas were loaded into every session while
              # Thunderbird is usually closed. Flip to true to re-enable.
              "enabled" = false;
              "command" = [
                "${pkgs.nodejs}/bin/node"
                "${thunderbirdMcp}/lib/thunderbird-mcp/mcp-bridge.cjs"
              ];
            };
            "roblox-mcp" = {
              "type" = "local";
              "enabled" = true;
              # Local checkout; build with `npm install` + `npm run build`.
              "command" = [
                "/mnt/data/OwnCloud/Projects/bobloxcripting/mcp/dist/roblox-mcp-adapter"
                "--server-name"
                "roblox-mcp"
              ];
            };
          };
        };

        "plugins" = [
          "@upstash/context7-opencode"
          "envsitter-guard@latest"
        ];
      };
      force = true;
    };
  };
}
