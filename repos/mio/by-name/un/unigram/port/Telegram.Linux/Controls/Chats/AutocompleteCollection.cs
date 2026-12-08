//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System.Collections;
using System.Collections.Generic;
using System.Linq;
using Microsoft.UI.Xaml.Controls;
using Telegram.Collections;

namespace Telegram.Controls.Chats
{
    public sealed partial class AutocompleteCollection : DiffObservableCollection<object>, IAutocompleteCollection
    {
        private IAutocompleteCollection _source;

        public AutocompleteCollection(IAutocompleteCollection source)
        {
            _source = source;
            Replace(source);
        }

        public IAutocompleteCollection Source => _source;

        public string Query => _source?.Query;

        public Orientation Orientation => _source?.Orientation ?? Orientation.Vertical;

        public bool InsertOnKeyDown => _source?.InsertOnKeyDown ?? false;

        public void Update(IAutocompleteCollection source)
        {
            if (_source != source)
            {
                Replace(source);
            }
        }

        public void Replace(IAutocompleteCollection source)
        {
            _source = source;
            ReplaceDiff(source?.Cast<object>().ToList() ?? new List<object>());
        }
    }
}
