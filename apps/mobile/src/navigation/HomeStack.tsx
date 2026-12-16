import { useTranslation } from 'react-i18next';
import { Stack } from 'expo-router';

import { HistoryButton } from '../screens/home/HistoryButton';
import { useTheme } from '../theme/ThemeProvider';

import { getCanvasStackScreenOptions } from './stackScreenOptions';

export function HomeStack() {
  const { t } = useTranslation(['navigation', 'home']);
  const { colors } = useTheme();

  return (
    <Stack screenOptions={getCanvasStackScreenOptions(colors)}>
      <Stack.Screen
        name="index"
        options={({ navigation }) => ({
          title: t('navigation:navigation.home'),
          headerBackTitle: '',
          headerLargeTitle: true,
          headerLeft: () => <HistoryButton onPress={() => navigation.navigate('History')} />,
        })}
      />
      <Stack.Screen
        name="BarcodeScanner"
        options={{ title: t('navigation:navigation.barcodeScanner') }}
      />
      <Stack.Screen
        name="SearchResult"
        options={{
          title: t('navigation:navigation.searchResult'),
          headerBackTitle: '',
          headerBackButtonDisplayMode: 'minimal',
          headerStyle: { backgroundColor: colors.groupedBackground },
          contentStyle: { backgroundColor: colors.groupedBackground },
        }}
      />
      <Stack.Screen
        name="History"
        options={{
          title: t('navigation:navigation.history'),
          headerBackTitle: '',
          headerBackButtonDisplayMode: 'minimal',
          headerLargeTitle: true,
          headerStyle: { backgroundColor: colors.groupedBackground },
          contentStyle: { backgroundColor: colors.groupedBackground },
        }}
      />
      <Stack.Screen name="SearchWebView" />
    </Stack>
  );
}
