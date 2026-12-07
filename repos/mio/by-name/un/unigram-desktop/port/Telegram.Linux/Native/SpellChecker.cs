//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Collections.Generic;

namespace Telegram.Native
{
    /// <summary>
    /// No system spelling provider is available through the Uno Skia host. The rich editor treats
    /// an empty result as "nothing misspelled" and keeps rendering without squiggles.
    /// </summary>
    public sealed partial class SpellChecker
    {
        private SpellChecker(string languageTag)
        {
            LanguageTag = languageTag;
        }

        public string LanguageTag { get; }
        public string Scripts => string.Empty;

        public static bool IsSupported(string languageTag) => false;

        public static SpellChecker Create(string languageTag) => null;

        public IList<int> Check(string text) => Array.Empty<int>();

        public IList<string> Suggest(string word) => Array.Empty<string>();

        public void Add(string word)
        {
        }

        public void Ignore(string word)
        {
        }
    }
}
