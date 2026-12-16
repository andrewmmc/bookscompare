import { useTranslation } from 'react-i18next';
import { memo, useMemo, useState } from 'react';

import { PaneHeader } from '../../layout/PaneHeader';
import { useTheme } from '../../theme/ThemeProvider';
import { SearchResultScreen } from './SearchResultScreen';

import type { ReactNode } from 'react';
import type { NativeStackNavigationOptions } from 'expo-router';
import type { SearchResultParams, WebViewScreenParams } from '../../navigation/types';
import type { SearchResultNavigation } from './SearchResultScreen';

type HeaderItem = NonNullable<NativeStackNavigationOptions['headerRight']>;

// Re-renders of the pane, such as the result's own header actions changing, must not re-render
// the result: its header effect would set the actions again and loop.
const MemoSearchResult = memo(SearchResultScreen);

const searchKey = (params: SearchResultParams) =>
  'isbn' in params ? `isbn:${params.isbn}` : `title:${params.title}`;

interface SearchResultPaneProps {
  params: SearchResultParams;
  /** Opens a store page. Keep it stable (`useCallback`), as the result's navigation depends on it. */
  onOpenPage: (page: WebViewScreenParams) => void;
  /** Bar button before the title, such as a back button. */
  leading?: ReactNode;
}

/**
 * Search result for one pane of `SplitPanes`, with its own bar holding the result's header actions,
 * since the stack header is hidden while split.
 */
export function SearchResultPane({ params, onOpenPage, leading }: SearchResultPaneProps) {
  const { t } = useTranslation('navigation');
  const { colors } = useTheme();
  const [actions, setActions] = useState<HeaderItem | null>(null);
  const navigation = useMemo<SearchResultNavigation>(
    () => ({
      navigate: (_screen, page) => onOpenPage(page),
      setOptions: ({ headerRight }) => setActions(() => headerRight ?? null),
    }),
    [onOpenPage]
  );
  const route = useMemo(() => ({ params }), [params]);

  return (
    <>
      <PaneHeader
        testID="search-result-pane-header"
        title={t('navigation:navigation.searchResult')}
        leading={leading}
        trailing={actions?.({ tintColor: colors.navigationAction, canGoBack: false })}
      />
      <MemoSearchResult key={searchKey(params)} navigation={navigation} route={route} />
    </>
  );
}
