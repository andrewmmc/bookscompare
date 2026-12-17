import { useTranslation } from 'react-i18next';
import Ionicons from '@expo/vector-icons/Ionicons';
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import {
  Keyboard,
  KeyboardAvoidingView,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TouchableWithoutFeedback,
  View,
} from 'react-native';

import { AppButton } from '../../components/AppButton';
import { AppTextField } from '../../components/AppTextField';
import { EmptyState } from '../../components/EmptyState';
import { track } from '../../analytics';
import { featureFlags } from '../../config/featureFlags';
import { getSpanPadding } from '../../layout/adaptiveLayout';
import { PaneBackButton, PaneHeader } from '../../layout/PaneHeader';
import { SplitPane, SplitPanes } from '../../layout/SplitPanes';
import { useReadablePadding, useSplitPaneLayouts } from '../../layout/useAdaptiveLayout';
import { spacing } from '../../theme/spacing';
import { useTheme } from '../../theme/ThemeProvider';
import { typography } from '../../theme/typography';
import { ShareButton, WebPage } from '../common/WebViewScreen';
import { HistoryButton } from './HistoryButton';
import { SearchResultPane } from './SearchResultPane';

import { normalizeIsbn, isValidIsbn } from '@bookscompare/contracts';
import type { NativeStackScreenProps } from 'expo-router';
import type { ThemeColors } from '../../theme/colors';
import type {
  HomeStackParamList,
  SearchResultParams,
  WebViewScreenParams,
} from '../../navigation/types';

type Props = NativeStackScreenProps<HomeStackParamList, 'index'>;

type SearchMode = 'isbn' | 'title';

const TITLE_MAX_LENGTH = 100;

interface SegmentedToggleProps<T extends string> {
  value: T;
  options: { value: T; label: string }[];
  onChange: (value: T) => void;
}

function SegmentedToggle<T extends string>({ value, options, onChange }: SegmentedToggleProps<T>) {
  const { colors } = useTheme();
  const styles = useMemo(() => createToggleStyles(colors), [colors]);

  return (
    <View style={styles.track} accessibilityRole="tablist">
      {options.map((option) => {
        const selected = option.value === value;
        return (
          <Pressable
            key={option.value}
            accessibilityRole="tab"
            accessibilityState={{ selected }}
            android_ripple={{ color: colors.rowPressed, borderless: false }}
            onPress={() => {
              if (!selected) {
                onChange(option.value);
              }
            }}
            style={({ pressed }) => [
              styles.segment,
              selected && styles.segmentSelected,
              pressed && !selected && styles.segmentPressed,
            ]}
          >
            <Text style={[styles.segmentLabel, selected && styles.segmentLabelSelected]}>
              {option.label}
            </Text>
          </Pressable>
        );
      })}
    </View>
  );
}

export function HomeScreen({ navigation, route }: Props) {
  const { t } = useTranslation(['home', 'navigation']);
  const { colors } = useTheme();
  const styles = useMemo(() => createStyles(colors), [colors]);
  const windowPadding = useReadablePadding(spacing.lg);
  const [mode, setMode] = useState<SearchMode>('isbn');
  const [isbn, setIsbn] = useState('');
  const [title, setTitle] = useState('');
  const [isInputFocused, setIsInputFocused] = useState(false);
  const splitLayouts = useSplitPaneLayouts();
  const contentPadding = splitLayouts
    ? getSpanPadding(splitLayouts.leading.readable, splitLayouts.leading.windowWidth, spacing.lg)
    : windowPadding;
  const isSplit = splitLayouts !== null;
  const params = route.params;
  const selectedIsbn = params && 'isbn' in params ? params.isbn : undefined;
  const selectedTitle = params && 'title' in params ? params.title : undefined;
  const selection = useMemo<SearchResultParams | undefined>(() => {
    if (selectedIsbn !== undefined) {
      return { isbn: selectedIsbn };
    }
    return selectedTitle !== undefined ? { title: selectedTitle } : undefined;
  }, [selectedIsbn, selectedTitle]);
  const pageUrl = params?.pageUrl;
  const pageTitle = params?.pageTitle ?? '';
  const page = useMemo<WebViewScreenParams | undefined>(
    () =>
      selection && pageUrl ? { title: pageTitle, url: pageUrl, showOptions: true } : undefined,
    [pageTitle, pageUrl, selection]
  );
  const wasSplit = useRef(isSplit);
  // While split, a store page opens beside the result, which moves to the leading pane.
  const openPage = useCallback(
    (next: WebViewScreenParams) => {
      if (selection) {
        navigation.replaceParams({ ...selection, pageTitle: next.title, pageUrl: next.url });
      }
    },
    [navigation, selection]
  );

  // Like a collapsing split view: folding pushes the shown result (and page), and unfolding moves
  // pushed ones back into the panes.
  useEffect(() => {
    if (wasSplit.current === isSplit) {
      return;
    }
    wasSplit.current = isSplit;

    if (!isSplit) {
      if (selection && navigation.isFocused()) {
        navigation.replaceParams(selection);
        navigation.navigate('SearchResult', selection);
        if (page) {
          navigation.navigate('SearchWebView', page);
        }
      }
      return;
    }

    const { routes } = navigation.getState();
    const [, result, webPage] = routes;
    if (result?.name !== 'SearchResult' || !result.params || routes.length > 3) {
      return;
    }
    const resultParams = result.params as SearchResultParams;
    if (routes.length === 2) {
      navigation.popTo('index', resultParams);
    } else if (webPage?.name === 'SearchWebView' && webPage.params) {
      const { title: pageTitle, url: pageUrl } = webPage.params as WebViewScreenParams;
      navigation.popTo('index', { ...resultParams, pageTitle, pageUrl });
    }
  }, [isSplit, navigation, page, selection]);

  // While split, the form shows the search beside it, including one opened from History, the
  // scanner or a link, so the two panes never disagree. Adjusted while rendering, as React
  // recommends for state derived from a changing prop.
  const shownSearch = isSplit && selection ? selection : null;
  const [syncedSearch, setSyncedSearch] = useState<SearchResultParams | null>(null);
  if (shownSearch !== syncedSearch) {
    setSyncedSearch(shownSearch);
    if (shownSearch && 'isbn' in shownSearch) {
      setMode('isbn');
      setIsbn(shownSearch.isbn);
    } else if (shownSearch) {
      setMode('title');
      setTitle(shownSearch.title);
    }
  }

  // The stack header would span both panes, so each pane shows its own bar instead.
  useLayoutEffect(() => {
    if (!isSplit) {
      return undefined;
    }
    navigation.setOptions({ headerShown: false });
    return () => navigation.setOptions({ headerShown: true });
  }, [isSplit, navigation]);

  const titleSearchEnabled = featureFlags.enableTitleSearch;
  const normalizedIsbn = normalizeIsbn(isbn);
  const trimmedTitle = title.trim();
  const canSearch =
    mode === 'isbn'
      ? isValidIsbn(normalizedIsbn)
      : titleSearchEnabled && trimmedTitle.length > 0 && trimmedTitle.length <= TITLE_MAX_LENGTH;

  const handleSearch = () => {
    if (!canSearch) {
      return;
    }

    if (mode === 'isbn') {
      track('home_click_search', { isbnLength: normalizedIsbn.length });
      openResult({ isbn: normalizedIsbn });
      return;
    }

    track('home_click_search_title', { titleLength: trimmedTitle.length });
    openResult({ title: trimmedTitle });
  };

  const openResult = (params: SearchResultParams) => {
    if (isSplit) {
      navigation.replaceParams(params);
    } else {
      navigation.navigate('SearchResult', params);
    }
  };

  const form = (
    <KeyboardAvoidingView
      behavior={Platform.select({ ios: 'padding', default: undefined })}
      style={styles.container}
    >
      <TouchableWithoutFeedback accessible={false} onPress={Keyboard.dismiss}>
        <ScrollView
          testID="home-scroll"
          style={styles.scroll}
          contentContainerStyle={[contentPadding, { paddingBottom: spacing.xl }]}
          contentInsetAdjustmentBehavior="automatic"
          keyboardShouldPersistTaps="handled"
        >
          <View style={styles.intro}>
            <View style={styles.iconCircle}>
              <Ionicons color={colors.accent} name="search" size={36} />
            </View>
            <Text style={styles.leadText}>
              {titleSearchEnabled
                ? t('home:home.leadTextWithTitleSearch')
                : t('home:home.leadText')}
            </Text>
          </View>

          {titleSearchEnabled ? (
            <View style={styles.segments}>
              <SegmentedToggle
                value={mode}
                onChange={(next) => {
                  track('home_change_mode', { mode: next });
                  setMode(next);
                }}
                options={[
                  { value: 'isbn', label: t('home:home.isbnTab') },
                  { value: 'title', label: t('home:home.titleTab') },
                ]}
              />
            </View>
          ) : null}

          <View style={styles.inputRow}>
            {mode === 'isbn' ? (
              <AppTextField
                key="isbn"
                autoFocus={isInputFocused}
                containerStyle={styles.input}
                autoCapitalize="characters"
                autoCorrect={false}
                inputMode="text"
                keyboardType="default"
                onChangeText={(value) => {
                  track('home_type_isbn');
                  setIsbn(value);
                }}
                onBlur={() => setIsInputFocused(false)}
                onFocus={() => setIsInputFocused(true)}
                onSubmitEditing={handleSearch}
                placeholder={t('home:home.isbnPlaceholder')}
                returnKeyType="search"
                value={isbn}
                onClear={() => setIsbn('')}
                clearAccessibilityLabel={t('home:home.clearAction')}
              />
            ) : (
              <AppTextField
                key="title"
                autoFocus={isInputFocused}
                containerStyle={styles.input}
                autoCapitalize="none"
                autoCorrect={false}
                inputMode="text"
                keyboardType="default"
                maxLength={TITLE_MAX_LENGTH}
                onChangeText={(value) => {
                  track('home_type_title');
                  setTitle(value);
                }}
                onBlur={() => setIsInputFocused(false)}
                onFocus={() => setIsInputFocused(true)}
                onSubmitEditing={handleSearch}
                placeholder={t('home:home.titlePlaceholder')}
                returnKeyType="search"
                value={title}
                onClear={() => setTitle('')}
                clearAccessibilityLabel={t('home:home.clearAction')}
              />
            )}
            {mode === 'isbn' ? (
              <Pressable
                accessibilityLabel={t('home:home.scanAction')}
                accessibilityRole="button"
                android_ripple={{ color: colors.rowPressed }}
                onPress={() => {
                  track('home_click_scan');
                  navigation.navigate('BarcodeScanner');
                }}
                style={({ pressed }) => [styles.scannerButton, pressed && styles.scannerPressed]}
              >
                <Ionicons color={colors.inkMuted} name="camera" size={22} />
              </Pressable>
            ) : null}
          </View>

          <AppButton
            disabled={!canSearch}
            fullWidth
            label={t('home:home.searchAction')}
            onPress={handleSearch}
            size="large"
            style={styles.searchButton}
          />
        </ScrollView>
      </TouchableWithoutFeedback>
    </KeyboardAvoidingView>
  );

  if (!splitLayouts) {
    return form;
  }

  // Panes keep their keys while their slots change, so the result moves beside a page without
  // remounting, and the form keeps its input while hidden.
  return (
    <SplitPanes layouts={splitLayouts}>
      <SplitPane
        key="form"
        testID="split-form-pane"
        slot={page ? 'hidden' : 'leading'}
        style={styles.formPane}
      >
        <PaneHeader
          testID="split-leading-header"
          large
          title={t('navigation:navigation.home')}
          trailing={<HistoryButton onPress={() => navigation.navigate('History')} />}
        />
        {form}
      </SplitPane>
      <SplitPane
        key="result"
        testID="split-result-pane"
        slot={page ? 'leading' : 'trailing'}
        style={styles.resultPane}
      >
        {selection ? (
          <SearchResultPane
            params={selection}
            onOpenPage={openPage}
            leading={
              page ? (
                <PaneBackButton onPress={() => navigation.replaceParams(selection)} />
              ) : undefined
            }
          />
        ) : (
          <EmptyState
            icon="book-outline"
            title={t('home:home.resultPlaceholderTitle')}
            description={t('home:home.resultPlaceholderDescription')}
          />
        )}
      </SplitPane>
      {page ? (
        <SplitPane
          key="page"
          testID="split-page-pane"
          slot="trailing"
          slidesIn
          style={styles.formPane}
        >
          <PaneHeader
            testID="web-page-pane-header"
            title={page.title}
            trailing={<ShareButton title={page.title} url={page.url} />}
          />
          <WebPage key={page.url} url={page.url} avoidsBottomBar={false} />
        </SplitPane>
      ) : null}
    </SplitPanes>
  );
}

const createStyles = (colors: ThemeColors) =>
  StyleSheet.create({
    container: {
      flex: 1,
      backgroundColor: colors.canvas,
    },
    scroll: {
      flex: 1,
    },
    formPane: {
      backgroundColor: colors.canvas,
    },
    resultPane: {
      backgroundColor: colors.groupedBackground,
    },
    intro: {
      paddingTop: spacing.md,
      paddingBottom: spacing.lg,
      alignItems: 'center',
    },
    iconCircle: {
      width: 72,
      height: 72,
      borderRadius: 36,
      alignItems: 'center',
      justifyContent: 'center',
      backgroundColor: colors.highlightSoft,
    },
    leadText: {
      ...typography.body,
      color: colors.ink,
      paddingTop: spacing.md,
      textAlign: 'center',
      maxWidth: 320,
    },
    segments: {
      marginBottom: spacing.md,
      alignItems: 'center',
    },
    inputRow: {
      flexDirection: 'row',
      alignItems: 'center',
      gap: spacing.sm,
    },
    input: {
      flex: 1,
    },
    scannerButton: {
      height: 44,
      width: 44,
      borderRadius: 22,
      backgroundColor: colors.controlBackground,
      alignItems: 'center',
      justifyContent: 'center',
      shadowColor: colors.shadow,
      shadowOpacity: 0.18,
      shadowRadius: 8,
      shadowOffset: { width: 0, height: 3 },
      elevation: 3,
    },
    scannerPressed: {
      opacity: 0.85,
      transform: [{ scale: 0.97 }],
    },
    searchButton: {
      marginTop: spacing.lg,
    },
  });

const createToggleStyles = (colors: ThemeColors) =>
  StyleSheet.create({
    track: {
      flexDirection: 'row',
      backgroundColor: colors.controlBackground,
      borderRadius: 100,
      padding: 4,
      alignSelf: 'center',
      minWidth: 220,
    },
    segment: {
      flex: 1,
      paddingVertical: spacing.xs,
      paddingHorizontal: spacing.md,
      borderRadius: 100,
      alignItems: 'center',
      justifyContent: 'center',
    },
    segmentSelected: {
      backgroundColor: colors.controlSelected,
      shadowColor: colors.shadow,
      shadowOpacity: 0.12,
      shadowRadius: 4,
      shadowOffset: { width: 0, height: 2 },
      elevation: 2,
    },
    segmentPressed: {
      opacity: 0.6,
    },
    segmentLabel: {
      ...typography.subhead,
      fontWeight: '500',
      color: colors.inkMuted,
    },
    segmentLabelSelected: {
      color: colors.ink,
      fontWeight: '600',
    },
  });
