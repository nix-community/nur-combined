{
  withSystem,
  inputs,
  self,
  ...
}:
{
  flake.vaultix = {
    nodes =
      let
        inherit (inputs.nixpkgs.lib) filterAttrs elem;
      in
      filterAttrs (
        n: _:
        !elem n [
          # "yidhra"
          "rescue"
          "bootstrap"
          # "hastur"
          # "kaambl"
        ]
      ) self.nixosConfigurations;
    identity = self + "/sec/age-yubikey-identity-7d5d5540.txt.pub";
    # The administrator identity uses the YubiKey's tagpq recipient.
    extraRecipients = [
      "age1pq17ja8e8n42dzawkksax0fxff83f6j5zv6d4jm3dt4ejq0t46zfh2xkvdg4lfe5mdhz5pkpud8k2ru0hrqxy2w9jxkx9yusxplwymrh2u6vp0he8fagapnj2vleq9r69969jgqwraltdtp4pfx6yu328m6qrhy2dw9v6t9yermvyjf9m8fwyy6gr39yx7f6vnuq85jc773x3zvx96pgwxujge8rq79jmsfqwx4x2wlzpcwjv6uwmjn98amhx72frdm8gwlt3slzau25evj225y92zxnzdv4xxzt76t6y9452t6es53gc8u6vvehpu3k6mcyzv5ctxt03zrxw482atjqvvvsqyy56u4m9494dy83dwqsjf4ypu3knjexu8ktf4ygdvfuasxd5axzxh5zw0ydqus6zz8dscewzl5rq6l24cxz6jyr2z87g5jsmehzp98764mcyg0mkjsqp4tx5d5x4r2tdawydjuxmx82tamha96y7rnx8yxmzjlxp2zsnwyx7cw8t3lv7qly2zn46nc7ap6vzgm39wj0symjkezj87g7amg083rtq7eey4p9pqftaut5ga3equ3gwfxntxt9arm36ys5cre9npng7u50x866gn6dm3mhlcvea9kj5z3zkyrr3alq4du2fw3qejrkj8ecs7acly3afkymeqzjf95zedwcutu7ewv55ez8mpxp0kl326582jsskv0swmgdnufgsqmdq9r8ftzq09ssvs264ah5sjr5krxvpyqn6a0xc4u3q8cz7tunqe8qk9levgmphv2tqqvx3l853n6ajdv75a3sp5ums5mnkyznya87tq22fv2wvc990qtn5ym00u0e9cwayfmtmgsa579k6vfzpg40gte6mzdgzqzkuaxvecxvhvh5dxtnvgxjtum29q8q9h3gu4d6ps7n6c56tcu9yfy43t34zvl9jsdp72qfu282t65drt20s2jgm9x7lxwmtp3v0s63u9gs232q5j5cqq2kz3qyhtktd3jf2vyegcee9sydzct2kp4q7dwj05ygkprna64fdfnreayh90ueysl6cvqf0rtxhtkg229yn69glyryzvl0578c4guu9y2y3223826mys0aaqt36yg5fmshqe3yxh6uk90cu78xpu8zt8qzw855gwvqe45aj4wnt6rpx5xdeakngyxntp699m8a54y4aee8eexw5upgrzqplvlpudkslw9dtls23syvz0pu3fejmr9n8hv4z32y044cc0wad68jfu4pkkq9uvhvjpshjlpc3yvf07phs8mgrr7hg6xkny60ydkjxqxz4tqz8z229d4secdk8x0x4564gd45m7crgxldfur93r3cke3un0sq2z8vm9quznr68qks8zchz5tsx4eq7sfwh8njc23n2zzktl2t58knsckns2zg5gke7fnnthyfsh8dyaw4z0n5x5majjs7t89y9z8nxevhszx2e9pssncth5zdkkyxr2yw67m0ywvgqap9uusr5n0q4s5zahjuzja0qg5x8yyghh3nxrk6al7hjfvk0fvdn0kjre7yk00w7jleyqksdsh7rzh9xhzq3wujujn2f2n4lfy3xrn5tajvx2yy3f0y3kqhg6ek7w4k92a5qf62g83zxvzf4u64wtpfwpvh3ffa27d4kuc2z94dg03vkde2ckrdfvm0cyxufuhqdccw589xj3gq2zepe9g68kxeq8fxy0ppw2ac34c79vkn7jt3yz6na3j2spul2wm5a4s453ut343xuyqrzhjgas597ptzg64yaxek0jy50et5zvjvj6mley888mpft2nyk54j2kfmmawc4rkyzs9rrul2quqd5j3vvrlvmelasz09f6mg7kjuf5rrv5acakm7nxud3tnmh6r4qnh6g5562m349a3n2lc4cpgdpf9kd438uus887h"
    ];
    defaultSecretDirectory = "./sec";
    cache = "./sec/.cache";
  };
  flake.modules.nixos.vaultix =
    { pkgs, ... }:
    {
      imports = [
        (import (inputs.vaultix.outPath + "/module"))
      ];

      vaultix.package = withSystem pkgs.stdenv.hostPlatform.system (
        { inputs', ... }: inputs'.vaultix.packages.default
      );
    };
}
