"""Enable the upstream shader warmup and compile-only mode on the native (macOS/Linux) host layer."""

from pathlib import Path
import sys


root = Path(sys.argv[1])
platform_name = sys.argv[2] if len(sys.argv) > 2 else "platform_mac.cpp"

warmup = root / "runtime/src/nvn/nvn_shader_warmup_ui.cpp"
text = warmup.read_text()
old = '''#else
    log("shader preparation: compile-only UI requires the Windows development build");
    return ShaderPreparationResult::Fatal;
#endif
'''
new = '''#else
    ShaderPreparationResult result = ShaderPreparationResult::Complete;
    try {
        ShaderWarmup warmup;
        ShaderWarmupProgress p;
        for (;;) {
            p = warmup.progress();
            if (p.finished) {
                result = p.fatal_error ? ShaderPreparationResult::Fatal :
                    (p.failed || p.asset_errors ? ShaderPreparationResult::Partial : ShaderPreparationResult::Complete);
                break;
            }
            std::printf("SP2_SHADER_PROGRESS scanned=%llu/%llu unique=%llu cached=%llu built=%llu failed=%llu errors=%llu active=%u queued=%u\\n",
                        (unsigned long long)p.scanned, (unsigned long long)p.files,
                        (unsigned long long)p.unique, (unsigned long long)p.cached,
                        (unsigned long long)p.built, (unsigned long long)p.failed,
                        (unsigned long long)p.asset_errors, p.active, p.queued);
            std::fflush(stdout);
            std::this_thread::sleep_for(std::chrono::milliseconds(500));
        }
        log("shader preparation: %llu unique, %llu cached, %llu built, %llu failed, %llu asset errors",
            (unsigned long long)p.unique, (unsigned long long)p.cached, (unsigned long long)p.built,
            (unsigned long long)p.failed, (unsigned long long)p.asset_errors);
    } catch (const std::exception& e) {
        log("shader warmup: %s", e.what());
        result = ShaderPreparationResult::Fatal;
    }
    return result;
#endif
'''
if text.count(old) != 1:
    raise SystemExit(f"warmup UI anchor count: {text.count(old)}")
warmup.write_text(text.replace(old, new))

platform = root / "runtime/src" / platform_name
text = platform.read_text()
old = '#include "platform.h"\n'
new = '#include "platform.h"\n#include "nvn/nvn_shader_warmup.h"\n'
if text.count(old) != 1:
    raise SystemExit(f"platform include anchor count: {text.count(old)}")
text = text.replace(old, new)
old = 'int main() {\n'
new = '''int main(int argc, char** argv) {
    if (argc == 2 && !std::strcmp(argv[1], "--compile-shaders-only"))
        return int(nx::nvn::prepare_shader_warmup());
    if (argc != 1) {
        std::fprintf(stderr, "usage: sp2recomp [--compile-shaders-only]\\n");
        return 1;
    }
'''
if text.count(old) != 1:
    raise SystemExit(f"platform main anchor count: {text.count(old)}")
text = text.replace(old, new)
platform.write_text(text)

hid = root / "runtime/src/hle_hid.cpp"
text = hid.read_text()
old = '#if defined(_WIN32)\n#include "mouse_gyro.h"\n#endif'
new = '#if defined(_WIN32) || defined(__APPLE__)\n#include "mouse_gyro.h"\n#endif'
if text.count(old) != 1:
    raise SystemExit(f"native six-axis header anchor count: {text.count(old)}")
text = text.replace(old, new)
old = "#if defined(_WIN32)\nvoid store_mouse_gyro_state"
new = "#if defined(_WIN32) || defined(__APPLE__)\nvoid store_mouse_gyro_state"
if text.count(old) != 1:
    raise SystemExit(f"native six-axis state helper anchor count: {text.count(old)}")
text = text.replace(old, new)
old = "#if defined(_WIN32)\n    // Compatibility single-state entry point; normal GetStates returns the"
new = "#if defined(_WIN32) || defined(__APPLE__)\n    // Compatibility single-state entry point; normal GetStates returns the"
if text.count(old) != 1:
    raise SystemExit(f"native six-axis single-state anchor count: {text.count(old)}")
text = text.replace(old, new)
old = "#if defined(_WIN32)\n    float pose_pitch,pose_yaw;"
new = "#if defined(_WIN32) || defined(__APPLE__)\n    float pose_pitch,pose_yaw;"
if text.count(old) != 1:
    raise SystemExit(f"native six-axis stream anchor count: {text.count(old)}")
hid.write_text(text.replace(old, new))
