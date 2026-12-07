//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Markup;
using Telegram.Common;

namespace Telegram.Navigation
{
    public partial class NavigationPage
    {
        protected void UnloadObject(DependencyObject element)
        {
            if (element != null)
            {
                XamlMarkupHelper.UnloadObject(element);
            }
        }

        protected void WhenViewModelReady(Func<bool> isReady, Action action)
        {
            if (action == null || isReady == null)
            {
                return;
            }

            if (isReady())
            {
                action();
                return;
            }

            var attempts = 0;

            void OnDataContextChanged(FrameworkElement sender, DataContextChangedEventArgs args)
            {
                if (isReady())
                {
                    DataContextChanged -= OnDataContextChanged;
                    action();
                }
                else if (++attempts > 8)
                {
                    DataContextChanged -= OnDataContextChanged;
                    Logger.Warning(string.Format("{0}: the expected view model never arrived; DataContext is {1}", GetType().Name, DataContext?.GetType().Name ?? "null"));
                }
            }

            DataContextChanged -= OnDataContextChanged;
            DataContextChanged += OnDataContextChanged;
        }
    }
}
