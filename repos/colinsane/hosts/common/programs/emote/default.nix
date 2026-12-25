{ ... }:
{
  sane.programs.emote = {
    # `emote` will show a first-run dialog based on what's in this directory.
    # mostly, it just keeps a LRU of previously-used emotes to optimize display order.
    # TODO: package [smile](https://github.com/mijorus/smile) for probably a better mobile experience.
    persist.byStore.plaintext = [ ".local/share/Emote" ];
  };
}
