using System;

namespace Telegram
{
    public static partial class Constants
    {
        static Constants()
        {
            ApiId = int.TryParse(Environment.GetEnvironmentVariable("UNIGRAM_API_ID"), out var apiId) ? apiId : 0;
            ApiHash = Environment.GetEnvironmentVariable("UNIGRAM_API_HASH") ?? string.Empty;
            AppChannel = "nix";
            BuildNumber = 0;
        }
    }
}
