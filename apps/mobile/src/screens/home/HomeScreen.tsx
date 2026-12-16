import { useTranslation } from 'react-i18next';
import Ionicons from '@expo/vector-icons/Ionicons';
import { memo, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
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
import { PaneHeader } from '../../layout/PaneHeader';
import { SplitPanes } from '../../layout/SplitPanes';
import { useReadablePadding, useSplitPaneLayouts } from '../../layout/useAdaptiveLayout';
import { spacing } from '../../theme/spacing';
import { useTheme } from '../../theme/ThemeProvider';
import { typography } from '../../theme/typography';
import { HistoryButton } from './HistoryButton';
import { SearchResultScreen } from './SearchResultScreen';

import { normalizeIsbn, isValidIsbn } from '@bookscompare/contracts';
import type { NativeStackNavigationOptions, NativeStackScreenProps } from 'expo-router';
import type { ThemeColors } from '../../theme/colors';
import type { HomeStackParamList, SearchResultParams } from '../../navigation/types';

type Props = NativeStackScreenProps<HomeStackParamList, 'index'>;

type SearchMode = 'isbn' | 'title';

type HeaderItem = NonNullable<NativeStackNavigationOptions['headerRight']>;

const TITLE_MAX_LENGTH = 100;

// Re-renders of the home screen, such as the result's own header actions changing, must not
// re-render the result: its header effect would set the actions again and loop.
const ResultPane = memo(SearchResultScreen);

const searchKey = (params: SearchResultParams) =>
  'isbn' in params ? `isbn:${params.isbn}` : `title:${params.title}`;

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
  const selection = route.params;
  const resultRoute = useMemo(() => selection && { params: selection }, [selection]);
  const wasSplit = useRef(isSplit);
  const [resultActions, setResultActions] = useState<HeaderItem | null>(null);
  // The result pane sets its header actions on this navigation; they show in the pane's own bar.
  const resultNavigation = useMemo(
    () => ({
      navigate: navigation.navigate,
      setOptions: ({ headerRight }: Partial<NativeStackNavigationOptions>) =>
        setResultActions(() => headerRight ?? null),
    }),
    [navigation]
  );

  // Like a collapsing split view: folding pushes the shown result, and unfolding moves a pushed
  // result back beside the form.
  useEffect(() => {
    if (wasSplit.current === isSplit) {
      return;
    }
    wasSplit.current = isSplit;

    if (!isSplit) {
      if (selection && navigation.isFocused()) {
        navigation.navigate('SearchResult', selection);
      }
      return;
    }

    const { routes } = navigation.getState();
    const top = routes[1];
    if (routes.length === 2 && top?.name === 'SearchResult' && top.params) {
      navigation.popTo('index', top.params as SearchResultParams);
    }
  }, [isSplit, navigation, selection]);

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

  return (
    <SplitPanes
      layouts={splitLayouts}
      leading={
        <>
          <PaneHeader
            testID="split-leading-header"
            large
            title={t('navigation:navigation.home')}
            trailing={<HistoryButton onPress={() => navigation.navigate('History')} />}
          />
          {form}
        </>
      }
      trailing={
        resultRoute ? (
          <>
            <PaneHeader
              testID="split-trailing-header"
              title={t('navigation:navigation.searchResult')}
              trailing={resultActions?.({ tintColor: colors.navigationAction, canGoBack: false })}
            />
            <ResultPane
              key={searchKey(resultRoute.params)}
              navigation={resultNavigation}
              route={resultRoute}
            />
          </>
        ) : (
          <EmptyState
            icon="book-outline"
            title={t('home:home.resultPlaceholderTitle')}
            description={t('home:home.resultPlaceholderDescription')}
          />
        )
      }
      leadingStyle={styles.formPane}
      trailingStyle={styles.resultPane}
    />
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
