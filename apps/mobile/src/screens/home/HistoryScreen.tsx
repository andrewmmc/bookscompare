import { useTranslation } from 'react-i18next';
import Ionicons from '@expo/vector-icons/Ionicons';
import { useMemo, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Snackbar } from 'react-native-paper';

import { track } from '../../analytics';
import {
  useClearHistory,
  useHistory,
  useRemoveHistoryEntry,
  useRestoreHistoryEntry,
} from '../../api/history';
import { useClearAllHeaderAction } from '../../components/ClearAllHeaderButton';
import { EmptyState } from '../../components/EmptyState';
import { SwipeToDeleteRow } from '../../components/SwipeToDeleteRow';
import { useShakeToUndo } from '../../hooks/useShakeToUndo';
import { AdaptiveList } from '../../layout/AdaptiveList';
import {
  useBottomBarInset,
  useReadablePadding,
  useSplitPaneLayouts,
} from '../../layout/useAdaptiveLayout';
import { formatDateTime } from '../../lib/datetime';
import { getHistoryEntryId } from '../../lib/history';
import { updatePreference, usePreferences } from '../../lib/preferences';
import { spacing } from '../../theme/spacing';
import { useTheme } from '../../theme/ThemeProvider';
import { typography } from '../../theme/typography';

import type { NativeStackScreenProps } from 'expo-router';
import type { HistoryEntry } from '../../lib/history';
import type { ThemeColors } from '../../theme/colors';
import type { HomeStackParamList } from '../../navigation/types';

type Props = NativeStackScreenProps<HomeStackParamList, 'History'>;

export function HistoryScreen({ navigation }: Props) {
  const { t } = useTranslation('library');
  const { colors } = useTheme();
  const styles = useMemo(() => createStyles(colors), [colors]);
  const snackbarPadding = useReadablePadding();
  const isSplit = useSplitPaneLayouts() !== null;
  const bottomBarInset = useBottomBarInset();
  const { data, isLoading } = useHistory();
  const removeHistoryEntry = useRemoveHistoryEntry();
  const restoreHistoryEntry = useRestoreHistoryEntry();
  const clearHistory = useClearHistory();
  const { historySortDirection = 'desc' } = usePreferences();
  const [openItemId, setOpenItemId] = useState<string | null>(null);
  const [undoCandidate, setUndoCandidate] = useState<HistoryEntry | null>(null);
  const [showUndoHint, setShowUndoHint] = useState(false);
  const headerStrings = useMemo(
    () => ({
      clearAllAction: t('library:history.clearAllAction'),
      clearAllConfirmTitle: t('library:history.clearAllConfirmTitle'),
      clearAllConfirmMessage: t('library:history.clearAllConfirmMessage'),
      clearAllConfirmAction: t('library:history.clearAllConfirmAction'),
      cancelAction: t('library:history.cancelAction'),
      sortAction: t('library:history.sortAction'),
      newestFirstAction: t('library:history.newestFirstAction'),
      oldestFirstAction: t('library:history.oldestFirstAction'),
    }),
    [t]
  );

  const entries = useMemo(
    () =>
      (data ?? [])
        .slice()
        .sort((a, b) =>
          historySortDirection === 'desc' ? b.viewedAt - a.viewedAt : a.viewedAt - b.viewedAt
        ),
    [historySortDirection, data]
  );

  const openEntry = (entry: HistoryEntry) => {
    track('history_open_entry', { type: entry.type });
    const params = entry.type === 'isbn' ? { isbn: entry.isbn } : { title: entry.title };
    if (isSplit) {
      navigation.popTo('index', params);
    } else {
      navigation.navigate('SearchResult', params);
    }
  };

  const handleRemove = (entry: HistoryEntry) => {
    track('history_remove_entry', { type: entry.type, source: 'history_swipe' });
    removeHistoryEntry.mutate(entry, {
      onSuccess: () => {
        setUndoCandidate(entry);
        setShowUndoHint(true);
      },
    });
  };

  useShakeToUndo(() => {
    if (!undoCandidate) {
      return;
    }
    const entry = undoCandidate;
    setUndoCandidate(null);
    setShowUndoHint(false);
    track('history_remove_undo', { type: entry.type, method: 'shake' });
    restoreHistoryEntry.mutate(entry);
  }, undoCandidate !== null);

  useClearAllHeaderAction({
    navigation,
    strings: headerStrings,
    clickEvent: 'history_click_clear_all',
    confirmEvent: 'history_clear_all_confirm',
    onConfirm: () => clearHistory.mutate(),
    clearDisabled: !data?.length,
    sortDirection: historySortDirection,
    onSortDirectionChange: (direction) => {
      track('history_change_sort', { direction });
      void updatePreference('historySortDirection', direction);
    },
  });

  const content =
    !isLoading && (!data || data.length === 0) ? (
      <EmptyState
        icon="time-outline"
        title={t('library:history.emptyTitle')}
        description={t('library:history.emptyDescription')}
      />
    ) : (
      <AdaptiveList
        testID="history-list"
        data={entries}
        keyExtractor={getHistoryEntryId}
        margin={spacing.md}
        singleColumn
        contentPaddingTop={spacing.md}
        contentPaddingBottom={spacing.xl}
        contentInsetAdjustmentBehavior="automatic"
        ItemSeparatorComponent={() => <View style={styles.separator} />}
        renderItem={({ item, isFirst, isLast }) => {
          const hasIsbnTitle = item.type === 'isbn' && Boolean(item.title);
          const primaryText =
            item.type === 'isbn'
              ? item.title || t('library:history.isbnLabel', { isbn: item.isbn })
              : item.title;
          const isbnLine = hasIsbnTitle
            ? t('library:history.isbnLabel', { isbn: item.isbn })
            : null;
          const itemId = getHistoryEntryId(item);
          return (
            <SwipeToDeleteRow
              deleteAccessibilityLabel={t('library:history.deleteAccessibilityLabel')}
              deleteLabel={t('library:history.deleteAction')}
              isFirst={isFirst}
              isLast={isLast}
              isOpen={openItemId === itemId}
              itemId={itemId}
              onClose={(closedItemId) => {
                setOpenItemId((current) => (current === closedItemId ? null : current));
              }}
              onDelete={() => handleRemove(item)}
              onOpen={setOpenItemId}
            >
              <Pressable
                accessibilityRole="button"
                android_ripple={{ color: colors.rowPressed }}
                onPress={() => openEntry(item)}
                style={({ pressed }) => [styles.row, pressed && styles.rowPressed]}
              >
                <View
                  style={[
                    styles.iconTile,
                    {
                      backgroundColor: item.type === 'isbn' ? colors.accent : colors.accentDeep,
                    },
                  ]}
                >
                  <Ionicons
                    color="#ffffff"
                    name={item.type === 'isbn' ? 'barcode' : 'search'}
                    size={16}
                  />
                </View>
                <View style={styles.body}>
                  <Text style={styles.title} numberOfLines={2}>
                    {primaryText}
                  </Text>
                  {isbnLine ? (
                    <Text style={styles.isbn} numberOfLines={1}>
                      {isbnLine}
                    </Text>
                  ) : null}
                  <Text style={styles.meta} numberOfLines={1}>
                    {t('library:history.viewedOn', { dateText: formatDateTime(item.viewedAt) })}
                  </Text>
                </View>
                <Ionicons color={colors.inkMuted} name="chevron-forward" size={16} />
              </Pressable>
            </SwipeToDeleteRow>
          );
        }}
      />
    );

  return (
    <View style={styles.container}>
      {content}
      <Snackbar
        duration={Snackbar.DURATION_LONG}
        onDismiss={() => {
          setShowUndoHint(false);
          setUndoCandidate(null);
        }}
        visible={showUndoHint}
        wrapperStyle={[snackbarPadding, { bottom: bottomBarInset }]}
      >
        {t('library:history.deletedUndoHint')}
      </Snackbar>
    </View>
  );
}

const createStyles = (colors: ThemeColors) =>
  StyleSheet.create({
    container: {
      flex: 1,
      backgroundColor: colors.groupedBackground,
    },
    separator: {
      height: StyleSheet.hairlineWidth,
      backgroundColor: colors.divider,
      marginLeft: spacing.md + 28 + spacing.sm,
    },
    row: {
      flexDirection: 'row',
      alignItems: 'center',
      paddingHorizontal: spacing.md,
      paddingVertical: spacing.sm + 2,
      backgroundColor: colors.surface,
      gap: spacing.sm,
    },
    rowPressed: {
      backgroundColor: colors.rowPressed,
    },
    iconTile: {
      width: 28,
      height: 28,
      borderRadius: 6,
      alignItems: 'center',
      justifyContent: 'center',
    },
    body: {
      flex: 1,
      gap: spacing.xxs,
    },
    title: {
      ...typography.subhead,
      color: colors.ink,
      fontWeight: '600',
    },
    isbn: {
      ...typography.footnote,
      color: colors.inkMuted,
    },
    meta: {
      ...typography.caption,
      color: colors.inkMuted,
    },
  });
