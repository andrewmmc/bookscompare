import { useTranslation } from 'react-i18next';
import Ionicons from '@expo/vector-icons/Ionicons';
import { Pressable, StyleSheet } from 'react-native';

import { track } from '../../analytics';
import { useTheme } from '../../theme/ThemeProvider';

/** Opens the search history, from the home header or the leading pane's bar. */
export function HistoryButton({ onPress }: { onPress: () => void }) {
  const { t } = useTranslation('home');
  const { colors } = useTheme();

  return (
    <Pressable
      accessibilityLabel={t('home:home.historyAction')}
      accessibilityRole="button"
      hitSlop={8}
      onPress={() => {
        track('home_click_history');
        onPress();
      }}
      style={({ pressed }) => [styles.button, pressed && styles.pressed]}
    >
      <Ionicons color={colors.ink} name="time-outline" size={24} />
    </Pressable>
  );
}

const styles = StyleSheet.create({
  button: {
    width: 34,
    height: 34,
    borderRadius: 17,
    alignItems: 'center',
    justifyContent: 'center',
  },
  pressed: {
    opacity: 0.6,
  },
});
