#include "controller_motion.h"
#include <nx/runtime.h>

#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <mutex>

extern "C" bool sp2_macbook_motion_start();

namespace {
using Clock = std::chrono::steady_clock;
std::once_flag g_start_once;
std::mutex g_motion_lock;
nx::plat::ControllerMotion g_motion;
uint64_t g_sensor_origin_ns = 0;
bool g_sensor_started = false;

uint64_t monotonic_ns() {
    return uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now().time_since_epoch()).count());
}

bool enabled() {
    const char* value = std::getenv("SP2_RECOMP_MACBOOK_GYRO");
    return value && value[0] == '1' && value[1] == '\0';
}

void start_sensor() {
    if (!enabled()) return;
    g_sensor_origin_ns = monotonic_ns();
    g_sensor_started = sp2_macbook_motion_start();
    if (!g_sensor_started) nx::log("macbook IMU: no built-in motion sensor found");
    else nx::log("macbook IMU: built-in accelerometer and gyroscope enabled");
}
}  // namespace

extern "C" void sp2_macbook_motion_sample(double seconds, const float* acceleration_g,
                                           const float* gyro_degrees_per_second, bool has_gyro) {
    if (!acceleration_g || !gyro_degrees_per_second || !std::isfinite(seconds) || seconds < 0) return;
    const uint64_t timestamp = g_sensor_origin_ns + uint64_t(seconds * 1'000'000'000.0);
    // The Mac base frame is x-right, y-away, z-up. Rotate it to SDL's x-right,
    // y-up, z-toward-user frame before the shared controller-to-HID conversion.
    const float acceleration_sdl[3] = {acceleration_g[0] * 9.80665f, acceleration_g[2] * 9.80665f,
                                       -acceleration_g[1] * 9.80665f};
    const float gyro_sdl[3] = {gyro_degrees_per_second[0] * 0.01745329252f,
                               gyro_degrees_per_second[2] * 0.01745329252f,
                               -gyro_degrees_per_second[1] * 0.01745329252f};
    std::lock_guard lock(g_motion_lock);
    g_motion.push_accel(timestamp, acceleration_sdl);
    if (has_gyro) g_motion.push_gyro(timestamp, gyro_sdl);
}

namespace nx::plat {

bool read_mouse_gyro(unsigned sensor, MouseGyroSample& sample) {
    std::call_once(g_start_once, start_sensor);
    if (!g_sensor_started) return false;
    std::lock_guard lock(g_motion_lock);
    return g_motion.read_states(sensor, &sample, 1) != 0;
}

unsigned read_mouse_gyro_states(unsigned sensor, MouseGyroSample* samples, unsigned capacity) {
    std::call_once(g_start_once, start_sensor);
    if (!g_sensor_started) return 0;
    std::lock_guard lock(g_motion_lock);
    return g_motion.read_states(sensor, samples, capacity);
}

}  // namespace nx::plat
