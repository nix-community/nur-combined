use std::sync::OnceLock;

unsafe extern "C" {
    fn sp2_macbook_motion_sample(
        seconds: f64,
        acceleration_g: *const f32,
        gyro_degrees_per_second: *const f32,
        has_gyro: bool,
    );
}

static STREAM: OnceLock<macbook_motion::Stream> = OnceLock::new();

#[unsafe(no_mangle)]
pub extern "C" fn sp2_macbook_motion_start() -> bool {
    let Some(stream) = macbook_motion::start(|sample| {
        let gyro = sample.gyro.unwrap_or([0.0; 3]);
        // The stream callback owns these arrays for the duration of this call.
        unsafe {
            sp2_macbook_motion_sample(
                sample.t,
                sample.accel.as_ptr(),
                gyro.as_ptr(),
                sample.gyro.is_some(),
            );
        }
    }) else {
        return false;
    };
    STREAM.set(stream).is_ok()
}
