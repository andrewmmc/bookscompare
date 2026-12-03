import { ActionSheetProvider } from '@expo/react-native-action-sheet';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { DarkTheme, DefaultTheme, ThemeProvider as NavigationThemeProvider } from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import { useCallback, useEffect, useMemo, useState } from 'react';
import { AppState } from 'react-native';
import { GestureHandlerRootView } from 'react-native-gesture-handler';
import { PaperProvider } from 'react-native-paper';
import { ReservedRegionsProvider } from 'react-native-reserved-regions';

import { initAnalytics, registerAnalyticsProperties, setAnalyticsEnabled } from './analytics';
import { FAVOURITES_QUERY_KEY } from './api/favourites';
import { HISTORY_QUERY_KEY } from './api/history';
import { AppStartupSkeleton } from './components/AppStartupSkeleton';
import { LanguageController } from './i18n/LanguageController';
import { runInitialIcloudSync, type InitialIcloudSyncResult } from './lib/icloudSync';
import { usePreferences, usePreferencesLoaded } from './lib/preferences';
import { RootNavigator } from './navigation/RootNavigator';
import { paperThemeDark, paperThemeLight } from './theme/paperTheme';
import { ThemeProvider, useTheme } from './theme/ThemeProvider';

const queryClient = new QueryClient();

function AppContent() {
  const { colors, scheme } = useTheme();
  const paperTheme = scheme === 'dark' ? paperThemeDark : paperThemeLight;
  const preferencesLoaded = usePreferencesLoaded();
  const { analyticsEnabled } = usePreferences();
  const [icloudSyncReady, setIcloudSyncReady] = useState(false);
  const applyIcloudSyncResult = useCallback((syncResult: InitialIcloudSyncResult) => {
    if (syncResult.history !== undefined) {
      queryClient.setQueryData(HISTORY_QUERY_KEY, syncResult.history);
    }
    if (syncResult.favourites !== undefined) {
      queryClient.setQueryData(FAVOURITES_QUERY_KEY, syncResult.favourites);
    }
  }, []);

  useEffect(() => {
    setAnalyticsEnabled(Boolean(analyticsEnabled));
    initAnalytics();
    registerAnalyticsProperties({ themeScheme: scheme });
  }, [analyticsEnabled, scheme]);

  useEffect(() => {
    if (!preferencesLoaded) {
      return;
    }

    let cancelled = false;
    let retryTimeout: ReturnType<typeof setTimeout> | null = null;
    let retriedPendingRemoteData = false;

    const syncFromIcloud = async (isInitialRun = false): Promise<void> => {
      let syncResult: InitialIcloudSyncResult;
      try {
        syncResult = await runInitialIcloudSync();
      } catch {
        return;
      }
      if (cancelled) {
        return;
      }

      applyIcloudSyncResult(syncResult);

      if (isInitialRun && syncResult.pendingRemoteData && !retriedPendingRemoteData) {
        retriedPendingRemoteData = true;
        retryTimeout = setTimeout(() => {
          void syncFromIcloud();
        }, 5000);
      }
    };

    const appStateSubscription = AppState.addEventListener('change', (nextState) => {
      if (nextState === 'active') {
        void syncFromIcloud();
      }
    });

    void syncFromIcloud(true).finally(() => {
      if (!cancelled) {
        setIcloudSyncReady(true);
      }
    });

    return () => {
      cancelled = true;
      if (retryTimeout) {
        clearTimeout(retryTimeout);
      }
      appStateSubscription.remove();
    };
  }, [applyIcloudSyncResult, preferencesLoaded]);

  const navigationTheme = useMemo(
    () => ({
      ...(scheme === 'dark' ? DarkTheme : DefaultTheme),
      colors: {
        ...(scheme === 'dark' ? DarkTheme.colors : DefaultTheme.colors),
        background: paperTheme.colors.background,
        card: paperTheme.colors.elevation.level2,
        border: paperTheme.colors.outlineVariant,
        primary: colors.navigationAction,
        text: paperTheme.colors.onSurface,
        notification: paperTheme.colors.secondary,
      },
    }),
    [colors.navigationAction, paperTheme, scheme]
  );

  return (
    <PaperProvider theme={paperTheme}>
      <ActionSheetProvider>
        <NavigationThemeProvider value={navigationTheme}>
          <StatusBar style={scheme === 'dark' ? 'light' : 'dark'} />
          {preferencesLoaded && icloudSyncReady ? <RootNavigator /> : <AppStartupSkeleton />}
        </NavigationThemeProvider>
      </ActionSheetProvider>
    </PaperProvider>
  );
}

/** Root layout, re-exported by `src/app/_layout.tsx`. Expo Router provides the safe area above it. */
export default function App() {
  return (
    <GestureHandlerRootView style={{ flex: 1 }}>
      <ReservedRegionsProvider style={{ flex: 1 }}>
        <QueryClientProvider client={queryClient}>
          <LanguageController>
            <ThemeProvider>
              <AppContent />
            </ThemeProvider>
          </LanguageController>
        </QueryClientProvider>
      </ReservedRegionsProvider>
    </GestureHandlerRootView>
  );
}
