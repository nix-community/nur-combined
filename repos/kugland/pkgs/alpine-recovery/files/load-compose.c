/* Sets the characters that dead keys and Compose make, like loadkeys does.
 * compose.nix generates accent_table.h from the keymap. */
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <linux/kd.h>
#include <linux/keyboard.h>

#include "accent_table.h"

int main(void) {
  static struct kbdiacrsuc table;
  int fd;

  /* Like loadkeys, keep the kernel's table if the keymap has none. */
  if (accent_table_size == 0)
    return 0;

  table.kb_cnt = accent_table_size;
  memcpy(table.kbdiacruc, accent_table, sizeof(accent_table));

  /* The table is the same for all consoles. /dev/console may be serial. */
  fd = open("/dev/tty0", O_RDWR | O_NOCTTY);
  if (fd < 0 || ioctl(fd, KDSKBDIACRUC, &table) < 0) {
    perror("load-compose");
    return 1;
  }
  return 0;
}
