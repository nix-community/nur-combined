/* Check that both effects run, and that noise cancellation removes steady noise
 * and keeps speech. Style transfer only enhances speech and removes no noise. */
#include <math.h>
#include <plugin_processor.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { BLOCK = 480, BLOCKS = 130, WARMUP = 100 };

enum status plugin_processor_create_nc(struct plugin_processor **out,
                                       const struct plugin_processor_config *config);
enum status plugin_processor_create_ast(struct plugin_processor **out,
                                        const struct plugin_processor_config *config);

static void require(int condition, const char *message) {
  if (condition) return;
  fprintf(stderr, "FAIL: %s\n", message);
  exit(1);
}

/* How much louder the output is than the input, in dB, from a given block on. */
static double gain(processor_create create, size_t rate, const float *input, int first) {
  const struct plugin_processor_config config = {
      .channels = 1, .block_size = BLOCK, .frame_rate = rate};
  struct plugin_processor *processor = NULL;
  require(create(&processor, &config) == StatusOk && processor, "cannot create a processor");
  double before = 0, after = 0;
  for (int block = 0; block < BLOCKS; ++block) {
    float samples[BLOCK];
    memcpy(samples, input + block * BLOCK, sizeof samples);
    const struct multi_slice in = {1, BLOCK, {samples}};
    struct multi_slice out = {0};
    require(processor->ops->run(processor, &in, &out) == StatusOk, "processing failed");
    require(out.channels == 1 && out.num_frames == BLOCK, "unexpected output shape");
    for (int i = 0; i < BLOCK; ++i) {
      require(isfinite(out.data[0][i]), "output is not finite");
      if (block < first) continue;
      before += (double)input[block * BLOCK + i] * input[block * BLOCK + i];
      after += (double)out.data[0][i] * out.data[0][i];
    }
  }
  require(processor->ops->destroy(processor) == StatusOk, "cannot destroy the processor");
  return 10 * log10(after / before + 1e-12);
}

int main(int argc, char **argv) {
  require(argc == 2, "expected a 48 kHz mono recording of speech");
  static float noise[BLOCKS * BLOCK], speech[BLOCKS * BLOCK];
  uint32_t random_state = 719;
  for (int i = 0; i < BLOCKS * BLOCK; ++i) {
    random_state = random_state * UINT32_C(1664525) + UINT32_C(1013904223);
    noise[i] = ((float)(random_state >> 8) / 8388608.0f - 1.0f) * 0.01f;
  }
  FILE *file = fopen(argv[1], "rb");
  require(file && fseek(file, 44, SEEK_SET) == 0, "cannot read the recording");
  for (int i = 0; i < BLOCKS * BLOCK; ++i) {
    int16_t sample;
    require(fread(&sample, sizeof sample, 1, file) == 1, "the recording is too short");
    speech[i] = sample / 32768.0f;
  }
  fclose(file);

  const double nc_noise = gain(plugin_processor_create_nc, 48000, noise, WARMUP);
  const double nc_speech = gain(plugin_processor_create_nc, 48000, speech, 0);
  gain(plugin_processor_create_ast, 24000, speech, 0);
  printf("noise cancellation: noise %.1f dB, speech %.1f dB\n", nc_noise, nc_speech);
  require(nc_noise < -20, "noise is still audible");
  require(nc_speech > -3, "speech was removed");
  return 0;
}
