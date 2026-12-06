"""Add native shader-compiler process support to the v5.5.2 macOS runtime."""

from pathlib import Path
import sys


def replace_once(text, old, new, label):
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"{label}: expected one anchor, found {count}")
    return text.replace(old, new, 1)


source = Path(sys.argv[1])
text = source.read_text()

text = replace_once(
    text,
    "#include <vector>\n",
    """#include <vector>
#ifndef _WIN32
#include <fcntl.h>
#include <signal.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <thread>
#include <unistd.h>
#endif
""",
    "POSIX includes",
)

text = replace_once(
    text,
    """    if(code!=0)throw CompilerExit(code,log);
}
#endif
}
""",
    """    if(code!=0)throw CompilerExit(code,log);
}

void validate_spv(const fs::path& spv, const fs::path& log, std::stop_token stop) {
    process(plat::shader_tools_root() / "spirv-val.exe",
            {L"--target-env", L"vulkan1.2", spv.wstring()}, log, stop);
}
#else
fs::path env_path(const char* name) {
    const char* value = std::getenv(name);
    if (!value || !*value) throw std::runtime_error(std::string(name) + " is not set");
    const auto path = fs::canonical(fs::u8path(value));
    plain(path);
    if (!fs::is_regular_file(path)) throw std::runtime_error(std::string(name) + " is not a file");
    return path;
}

fs::path dotnet_path() { return env_path("SP2_DOTNET"); }
fs::path validator_path() {
    const char* value = std::getenv("SP2_SPIRV_VAL");
    if (value && *value) return env_path("SP2_SPIRV_VAL");
    const auto bundled = plat::shader_tools_root() / "spirv-val";
    plain(bundled);
    if (!fs::is_regular_file(bundled)) throw std::runtime_error("spirv-val is not installed");
    return bundled;
}

struct CompilerExit : std::runtime_error {
    int code;
    CompilerExit(int value, const fs::path& log)
        : std::runtime_error("compiler/validator failed; see " + utf8(log)), code(value) {}
};

void process_native(const fs::path& exe, const std::vector<std::string>& args,
                    const fs::path& log, std::stop_token stop) {
    plain(exe);
    if (stop.stop_requested()) throw std::runtime_error("shader compiler cancelled");
    int output = open(log.c_str(), O_WRONLY | O_CREAT | O_EXCL, 0600);
    if (output < 0) throw std::runtime_error("cannot create compiler log");
    int input = open("/dev/null", O_RDONLY);
    if (input < 0) {
        close(output);
        throw std::runtime_error("cannot open compiler input");
    }

    std::vector<char*> argv;
    argv.push_back(const_cast<char*>(exe.c_str()));
    for (const auto& arg : args) argv.push_back(const_cast<char*>(arg.c_str()));
    argv.push_back(nullptr);

    pid_t child = fork();
    if (child < 0) {
        close(input);
        close(output);
        throw std::runtime_error("cannot start shader compiler/validator");
    }
    if (child == 0) {
        dup2(input, STDIN_FILENO);
        dup2(output, STDOUT_FILENO);
        dup2(output, STDERR_FILENO);
        close(input);
        close(output);
        execv(exe.c_str(), argv.data());
        _exit(127);
    }
    close(input);
    close(output);

    const auto until = std::chrono::steady_clock::now() + std::chrono::seconds(90);
    int status = 0;
    while (true) {
        const pid_t waited = waitpid(child, &status, WNOHANG);
        if (waited == child) break;
        if (waited < 0) throw std::runtime_error("cannot wait for shader compiler");
        if (stop.stop_requested() || std::chrono::steady_clock::now() >= until) {
            kill(child, SIGKILL);
            waitpid(child, &status, 0);
            throw std::runtime_error("shader compiler cancelled or timed out (90 seconds)");
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(100));
    }
    const int code = WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
    if (code != 0) throw CompilerExit(code, log);
}

void validate_spv(const fs::path& spv, const fs::path& log, std::stop_token stop) {
    process_native(validator_path(), {"--target-env", "vulkan1.2", utf8(spv)}, log, stop);
}
#endif
}
""",
    "POSIX process implementation",
)

text = replace_once(
    text,
    """        for (const char* name : {"spirv_harness.dll", "spirv_harness.runtimeconfig.json", "spirv_harness.deps.json", "spirv-val.exe"})
            if (!fs::is_regular_file(tools / name)) throw std::runtime_error("shader compiler bundle is missing");
            else plain(tools / name);
#ifdef _WIN32
        plain(dotnet_path());
        if (!fs::is_regular_file(dotnet_path())) throw std::runtime_error("installed .NET 10 is missing");
        return true;
#else
        throw std::runtime_error("native shader compiler requires Windows");
#endif
""",
    """        for (const char* name : {"spirv_harness.dll", "spirv_harness.runtimeconfig.json", "spirv_harness.deps.json"})
            if (!fs::is_regular_file(tools / name)) throw std::runtime_error("shader compiler bundle is missing");
            else plain(tools / name);
        plain(dotnet_path());
        plain(validator_path());
        return true;
""",
    "shader compiler availability",
)

text = replace_once(
    text,
    """#ifdef _WIN32
        try {
            process(plat::shader_tools_root()/"spirv-val.exe",{L"--target-env",L"vulkan1.2",spv.wstring()},run/(name+".log"),stop);
            return true;
        }catch(const CompilerExit& e){if(e.code==1)return false;throw;}
#else
        throw std::runtime_error("manual shader verification requires Windows");
#endif
""",
    """        try {
            validate_spv(spv, run/(name+".log"), stop);
            return true;
        } catch (const CompilerExit& e) {
            if (e.code == 1) return false;
            throw;
        }
""",
    "manual shader validation",
)

text = replace_once(
    text,
    """#ifdef _WIN32
std::unique_ptr<ShaderInfo> finish_shader(const ShaderCompileJob& job, const ShaderInput& input,
""",
    """std::unique_ptr<ShaderInfo> finish_shader(const ShaderCompileJob& job, const ShaderInput& input,
""",
    "finish_shader guard start",
)

text = replace_once(
    text,
    """        process(tools / "spirv-val.exe", {L"--target-env", L"vulkan1.2", (output / (job.hash + ".spv")).wstring()},
                validator_log, stop);
""",
    """        validate_spv(output / (job.hash + ".spv"), validator_log, stop);
""",
    "finish_shader validator",
)

marker = "// Extract exactly one row;"
index = text.index(marker)
prefix = text[:index]
if not prefix.endswith("#endif\n"):
    raise SystemExit("finish_shader guard end: missing #endif before batch_record")
text = prefix[: -len("#endif\n")] + text[index:]

text = replace_once(
    text,
    """#else
        throw std::runtime_error("automatic compiler is available in the Windows development build");
#endif
""",
    """#else
        const auto run = fs::u8path(job.directory), tools = plat::shader_tools_root();
        plain(tools / "spirv_harness.dll");
        process_native(dotnet_path(), {utf8(tools / "spirv_harness.dll"), "--batch", utf8(run / "input"),
                         "--out", utf8(run / "output"), "--jobs", "1", "--no-val"},
                       run / "translator.log", stop);
        return finish_shader(job, input, run / "output", run / "validator.log", stop, error);
#endif
""",
    "native single-shader compile",
)

text = replace_once(
    text,
    """        } catch (const std::exception& e) { for (auto i : indices) if (!succeeded[i]) errors[i] = e.what(); }
#endif
    }
""",
    """        } catch (const std::exception& e) { for (auto i : indices) if (!succeeded[i]) errors[i] = e.what(); }
#else
        try {
            const auto parent = root() / "shader-compile", tools = plat::shader_tools_root();
            plain(parent);
            fs::path run;
            const auto stamp = std::chrono::steady_clock::now().time_since_epoch().count();
            for (unsigned n = 0; n < 100; ++n) {
                auto next = parent / ("batch-" + std::to_string(stamp) + "-" + std::to_string(n));
                if (fs::create_directory(next)) { run = next; break; }
            }
            if (run.empty()) throw std::runtime_error("cannot create exclusive shader batch");
            fs::create_directory(run / "input");
            fs::create_directory(run / "publish");
            std::vector<size_t> staged;
            std::vector<ShaderInput> staged_inputs;
            for (auto i : indices) {
                try {
                    auto input = load_input(jobs[i]);
                    const auto source = fs::u8path(jobs[i].directory) / "input";
                    stage_input(source / ("code_" + jobs[i].hash + ".bin"), run / "input" / ("code_" + jobs[i].hash + ".bin"));
                    stage_input(source / ("ctrl_" + jobs[i].hash + ".bin"), run / "input" / ("ctrl_" + jobs[i].hash + ".bin"));
                    staged.push_back(i);
                    staged_inputs.push_back(std::move(input));
                } catch (const std::exception& e) { errors[i] = e.what(); }
            }
            if (staged.empty()) continue;
            try {
                plain(tools / "spirv_harness.dll");
                process_native(dotnet_path(), {utf8(tools / "spirv_harness.dll"), "--batch", utf8(run / "input"),
                                 "--out", utf8(run / "output"), "--jobs", "1", "--no-val"},
                               run / "translator.log", stop);
            } catch (const std::exception& e) { for (auto i : staged) errors[i] = e.what(); }
            if (stop.stop_requested()) break;
            const auto metadata = read(run / "output" / "results.tsv", 32u << 20);
            for (size_t at = 0; at < staged.size(); ++at) {
                const auto i = staged[at];
                try {
                    if (stop.stop_requested()) break;
                    const auto& input = staged_inputs[at];
                    const auto output = run / "publish" / jobs[i].hash;
                    fs::create_directory(output);
                    const auto row = batch_record(metadata, jobs[i].hash);
                    write(output / "results.tsv", row.data(), row.size(), false);
                    fs::rename(run / "output" / (jobs[i].hash + ".spv"), output / (jobs[i].hash + ".spv"));
                    succeeded[i] = bool(finish_shader(jobs[i], input, output,
                        fs::u8path(jobs[i].directory) / "batch-validator.log", stop, errors[i]));
                    if (succeeded[i]) errors[i].clear();
                } catch (const std::exception& e) { errors[i] = e.what(); }
            }
        } catch (const std::exception& e) { for (auto i : indices) if (!succeeded[i]) errors[i] = e.what(); }
#endif
    }
""",
    "native shader batch compile",
)

source.write_text(text)
