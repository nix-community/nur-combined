//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using LinqToVisualTree;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using System;
using System.Collections.Generic;
using System.IO;
using Windows.Foundation;

namespace Telegram.Common
{
    public static class ContentTemplateRootEx
    {
        private const int MaxDepth = 16;

        /// <summary>
        /// In Uno, ContentControl.ContentTemplateRoot stays null when a ControlTemplate is set;
        /// walk down to the template's ContentPresenter to find the expanded item root.
        /// </summary>
        public static UIElement GetContentTemplateRootEx(this ContentControl container)
        {
            if (container == null)
            {
                return null;
            }

            return container.ContentTemplateRoot ?? FindPresenterContent(container, 0);
        }

        public static T ContentTemplateRootAs<T>(this ContentControl container) where T : class
        {
            return GetContentTemplateRootEx(container) as T;
        }

        private static UIElement FindPresenterContent(DependencyObject element, int depth)
        {
            if (depth > MaxDepth)
            {
                return null;
            }

            var count = VisualTreeHelper.GetChildrenCount(element);

            for (int i = 0; i < count; i++)
            {
                var child = VisualTreeHelper.GetChild(element, i);

                if (child is ContentPresenter presenter)
                {
                    if (presenter.ContentTemplateRoot != null)
                    {
                        return presenter.ContentTemplateRoot;
                    }

                    continue;
                }

                var nested = FindPresenterContent(child, depth + 1);
                if (nested != null)
                {
                    return nested;
                }
            }

            return null;
        }
    }

    public static partial class Extensions
    {
        public static IEnumerable<IList<T>> ToChunks<T>(this List<T> enumerable, int chunkSize)
        {
            int itemsReturned = 0;
            int count = enumerable.Count;
            while (itemsReturned < count)
            {
                int currentChunkSize = Math.Min(chunkSize, count - itemsReturned);
                yield return enumerable.GetRange(itemsReturned, currentChunkSize);
                itemsReturned += currentChunkSize;
            }
        }

        public static UIElement ContentRoot(this ContentControl container)
        {
            return container.GetContentTemplateRootEx();
        }

        public static MenuFlyoutPresenter Presenter(this MenuFlyout flyout)
        {
            if (flyout == null || flyout.Items.Count == 0)
            {
                return null;
            }

            var first = flyout.Items[0];
            var presenter = first.GetParent<MenuFlyoutPresenter>();
            if (presenter != null)
            {
                return presenter;
            }

            var xamlRoot = flyout.XamlRoot ?? first.XamlRoot;
            if (xamlRoot == null)
            {
                return null;
            }

            foreach (var popup in VisualTreeHelper.GetOpenPopupsForXamlRoot(xamlRoot))
            {
                if (popup.Child is MenuFlyoutPresenter child && child.Items.Contains(first))
                {
                    return child;
                }

                if (popup.Child is DependencyObject root)
                {
                    foreach (var nested in root.Descendants<MenuFlyoutPresenter>())
                    {
                        if (nested.Items.Contains(first))
                        {
                            return nested;
                        }
                    }
                }
            }

            return null;
        }

        public static double GetNamedNumber(this System.Text.Json.Nodes.JsonObject obj, string name, double defaultValue)
        {
            return obj[name] is System.Text.Json.Nodes.JsonValue value && value.TryGetValue(out double result)
                ? result
                : defaultValue;
        }

        public static string GetNamedString(this System.Text.Json.Nodes.JsonObject obj, string name, string defaultValue)
        {
            return obj[name] is System.Text.Json.Nodes.JsonValue value && value.TryGetValue(out string result)
                ? result
                : defaultValue;
        }

        public static bool GetNamedBoolean(this System.Text.Json.Nodes.JsonObject obj, string name, bool defaultValue)
        {
            return obj[name] is System.Text.Json.Nodes.JsonValue value && value.TryGetValue(out bool result)
                ? result
                : defaultValue;
        }

        public static int ToTimestamp(this DateTime dateTime)
        {
            return (int)(dateTime.ToUniversalTime() - DateTime.UnixEpoch).TotalSeconds;
        }

        public static long ToTimestampMilliseconds(this DateTime dateTime)
        {
            return (long)(dateTime.ToUniversalTime() - DateTime.UnixEpoch).TotalMilliseconds;
        }

        public static bool IntersectsWith(this Rect a, Rect b)
        {
            return (b.X <= a.X + a.Width) &&
                (a.X <= b.X + b.Width) &&
                (b.Y <= a.Y + a.Height) &&
                (a.Y <= b.Y + b.Height);
        }

        public static void Shiftino<T>(this T[] array, int offset)
        {
            if (offset < 0)
            {
                while (offset < 0)
                {
                    var element = array[array.Length - 1];
                    Array.Copy(array, 0, array, 1, array.Length - 1);
                    array[0] = element;
                    offset += 1;
                }
            }
            else if (offset > 0)
            {
                while (offset > 0)
                {
                    var element = array[0];
                    Array.Copy(array, 1, array, 0, array.Length - 1);
                    array[array.Length - 1] = element;
                    offset -= 1;
                }
            }
        }

        public static string MakeRelativePath(string fromPath, string toPath)
        {
            if (string.IsNullOrEmpty(fromPath))
            {
                throw new ArgumentNullException(nameof(fromPath));
            }

            if (string.IsNullOrEmpty(toPath))
            {
                throw new ArgumentNullException(nameof(toPath));
            }

            var fromUri = new Uri(fromPath);
            var toUri = new Uri(toPath);

            if (fromUri.Scheme != toUri.Scheme)
            {
                return toPath;
            }

            var relativeUri = fromUri.MakeRelativeUri(toUri);
            var relativePath = Uri.UnescapeDataString(relativeUri.ToString());

            if (toUri.Scheme.Equals("file", StringComparison.OrdinalIgnoreCase))
            {
                relativePath = relativePath.Replace(Path.AltDirectorySeparatorChar, Path.DirectorySeparatorChar);
            }

            return relativePath;
        }

        public static SvgImageSource ToSvg(string path, int width = 0, int height = 0)
        {
            return string.IsNullOrEmpty(path) ? null : new SvgImageSource(UriEx.ToLocal(path));
        }

        public static int GetNamedInt32(this System.Text.Json.Nodes.JsonObject obj, string name, int defaultValue)
        {
            return obj[name] is System.Text.Json.Nodes.JsonValue value && value.TryGetValue(out int result)
                ? result
                : defaultValue;
        }

        public static long GetNamedInt64(this System.Text.Json.Nodes.JsonObject obj, string name, long defaultValue)
        {
            if (obj[name] is System.Text.Json.Nodes.JsonValue value)
            {
                if (value.TryGetValue(out long result))
                {
                    return result;
                }
                else if (value.TryGetValue(out string text) && long.TryParse(text, out result))
                {
                    return result;
                }
            }

            return defaultValue;
        }
    }
}

namespace Telegram.Controls
{
    public static class TextBoxExtensions
    {
        public static bool FocusInput(this TextBox textBox, FocusState state)
        {
            return textBox.Focus(state);
        }
    }
}
