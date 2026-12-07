//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

// Upstream 12.10 renamed the native class PlaceholderImageHelper to Direct2DDevice (and
// Common/PlaceholderHelper.cs to Common/Direct2D.cs with it). This head builds a managed
// stand-in that still carries the old name in Telegram.Linux/Native/PlaceholderImageHelper.cs,
// and it is named from nine files; one global alias is cheaper than renaming the type and
// keeps the stub's own history readable.
global using Direct2DDevice = Telegram.Native.PlaceholderImageHelper;

// Upstream 12.10 renamed its host page RootPage -> RootWindow. This head has its own RootPage
// (Telegram.Linux/Hubs/RootPage.xaml.cs) in the same namespace playing the same role, so shared
// code that names RootWindow resolves to it here.
global using RootWindow = Telegram.Views.Host.RootPage;

// The 13.3.1 shared sources still use the pre-rename names on Linux. These aliases map them to
// the managed Linux implementation or to the new ModalPopup implementation.
global using ContentPopup = Telegram.Controls.ModalPopup;

// WinUI 3 exposes these through GlobalUsings.WinUI.cs. The Linux head selects MUX namespaces
// directly in the source, so the types it relied on receiving from those imports are named here.
global using CompositionPathGeometry = Microsoft.UI.Composition.CompositionPathGeometry;
global using ContextRequestedEventArgs = Microsoft.UI.Xaml.Input.ContextRequestedEventArgs;
global using ShapeVisual = Microsoft.UI.Composition.ShapeVisual;
global using Visual = Microsoft.UI.Composition.Visual;
global using DirectTextBlock = Telegram.Controls.FormattedTextBlock;
global using LottieAnimation = RLottie.LottieAnimation;
global using RichText = Telegram.Td.Api.RichText;
global using BackgroundFill = Telegram.Td.Api.BackgroundFill;
global using ThemeSettings = Telegram.Td.Api.ThemeSettings;

// Upstream projects build with implicit usings. Keep the explicit Linux project but supply the
// framework namespaces the 13.3.1 sources assume.
global using System.Collections.Concurrent;
global using System.Collections.ObjectModel;
global using System.Collections.Specialized;
global using System.ComponentModel;
global using System.Threading.Tasks;
global using System;
global using System.Collections.Generic;
global using System.Globalization;
global using System.Linq;
global using System.Numerics;
global using System.Text;
global using Windows.Data.Json;
global using Microsoft.UI.Xaml.Navigation;
global using Telegram.Navigation.Services;
global using Telegram.Navigation;
global using Telegram.Services;
global using Telegram.Services.Settings;
