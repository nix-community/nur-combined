//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System.Collections.Generic;
using Telegram.Td.Api;
using Windows.UI;

namespace Telegram.Services.Settings
{
    public partial class AppearanceSettings
    {
        public IReadOnlyDictionary<TelegramThemeType, Color> Accents => ThemeInfoBase.Accents;

        public ThemeSettings this[TelegramTheme theme] => GetSettings(theme);
    }
}
