import { useTranslation } from 'react-i18next';
import Ionicons from '@expo/vector-icons/Ionicons';
import { useLayoutEffect, useMemo, useState } from 'react';
import { Pressable, Share, StyleSheet, View } from 'react-native';
import { WebView } from 'react-native-webview';

import { track } from '../../analytics';
import { EmptyState } from '../../components/EmptyState';
import { LoadingOverlay } from '../../components/LoadingOverlay';
import { useBottomBarInset, useSafePaneMargins } from '../../layout/useAdaptiveLayout';
import { getSecureWebOrigin, openExternalUrl } from '../../lib/linking';
import { useTheme } from '../../theme/ThemeProvider';

import type { NativeStackScreenProps } from 'expo-router';
import type { ThemeColors } from '../../theme/colors';
import type {
  AboutStackParamList,
  FavouritesStackParamList,
  HomeStackParamList,
} from '../../navigation/types';

type Props =
  | NativeStackScreenProps<HomeStackParamList, 'SearchWebView'>
  | NativeStackScreenProps<FavouritesStackParamList, 'SearchWebView'>
  | NativeStackScreenProps<AboutStackParamList, 'AboutWebView'>;

type LoadState = 'loading' | 'ready' | 'not-found' | 'error';

export function ShareButton({ title, url }: { title: string; url: string }) {
  const { t } = useTranslation('common');
  const { colors } = useTheme();
  const styles = useMemo(() => createStyles(colors), [colors]);

  return (
    <Pressable
      accessibilityLabel={t('common:webview.shareAccessibility')}
      accessibilityRole="button"
      hitSlop={12}
      onPress={() => {
        track('webview_share');
        void Share.share({ title, message: url, url }).catch(() => {
          // Fall back to opening the URL externally if sharing is unavailable.
          void openExternalUrl(url);
        });
      }}
      style={({ pressed }) => [styles.headerButton, pressed && styles.headerButtonPressed]}
    >
      <Ionicons color={colors.navigationAction} name="share-outline" size={22} />
    </Pressable>
  );
}

export function WebViewScreen({ navigation, route }: Props) {
  const { title, url, showOptions } = route.params;

  useLayoutEffect(() => {
    navigation.setOptions({
      title,
      ...(showOptions ? { headerRight: () => <ShareButton title={title} url={url} /> } : {}),
    });
  }, [navigation, showOptions, title, url]);

  return <WebPage key={url} url={url} />;
}

interface WebPageProps {
  url: string;
  /**
   * Keeps the page above a bottom tab bar. Turn off where the tab bar cannot be below the page,
   * such as a split-view pane beside the iPhone Duo side rail.
   */
  avoidsBottomBar?: boolean;
}

/** In-app page for `url`. Key it by `url` so its load state resets when the page changes. */
export function WebPage({ url, avoidsBottomBar = true }: WebPageProps) {
  const { t } = useTranslation('common');
  const { colors, scheme } = useTheme();
  const styles = useMemo(() => createStyles(colors), [colors]);
  const bottomBarInset = useBottomBarInset();
  // Web pages can't avoid the fold or the side rail themselves, so keep the page clear of both.
  const paneMargins = useSafePaneMargins();
  const initialOrigin = useMemo(() => getSecureWebOrigin(url), [url]);
  const [loadState, setLoadState] = useState<LoadState>(initialOrigin ? 'loading' : 'error');
  const injectedJavaScript = useMemo(
    () => `
      (function () {
        document.documentElement.style.colorScheme = '${scheme}';
        var style = document.getElementById('bookscompare-color-scheme');
        if (!style) {
          style = document.createElement('style');
          style.id = 'bookscompare-color-scheme';
          (document.head || document.documentElement).appendChild(style);
        }
        style.textContent = ':root { color-scheme: ${scheme}; } body { background-color: ${colors.canvas}; }';
      })();
      true;
    `,
    [colors.canvas, scheme]
  );

  if (loadState === 'not-found') {
    return (
      <EmptyState
        icon="document-text"
        title={t('common:webview.notFoundTitle')}
        description={t('common:webview.notFoundDescription')}
        actionLabel={t('common:webview.notFoundAction')}
        onAction={() => void openExternalUrl(url)}
        containerStyle={styles.container}
      />
    );
  }

  if (loadState === 'error') {
    return (
      <EmptyState
        icon="cloud-offline"
        title={t('common:webview.errorTitle')}
        description={t('common:webview.errorDescription')}
        actionLabel={t('common:webview.errorAction')}
        onAction={() => void openExternalUrl(url)}
        containerStyle={styles.container}
      />
    );
  }

  return (
    <View style={styles.container}>
      <WebView
        onShouldStartLoadWithRequest={(request) => {
          if (request.url === 'about:blank') {
            return true;
          }

          const requestOrigin = getSecureWebOrigin(request.url);
          if (requestOrigin === initialOrigin) {
            return true;
          }

          // Embedded frames (such as a store's YouTube trailer) load in the page; opening them
          // externally would leave the app as soon as the page loads.
          if (request.isTopFrame === false) {
            return requestOrigin !== null;
          }

          if (requestOrigin) {
            void openExternalUrl(request.url);
          }
          return false;
        }}
        onError={() => setLoadState('error')}
        onHttpError={({ nativeEvent }) => {
          setLoadState(nativeEvent.statusCode === 404 ? 'not-found' : 'error');
        }}
        onLoadEnd={() => {
          setLoadState((currentState) => (currentState === 'loading' ? 'ready' : currentState));
        }}
        injectedJavaScriptBeforeContentLoaded={injectedJavaScript}
        injectedJavaScript={injectedJavaScript}
        forceDarkOn={scheme === 'dark'}
        source={{ uri: url }}
        style={[
          styles.webview,
          paneMargins,
          { marginBottom: avoidsBottomBar ? bottomBarInset : 0 },
        ]}
      />
      {loadState === 'loading' ? <LoadingOverlay label={t('common:webview.loadingLabel')} /> : null}
    </View>
  );
}

const createStyles = (colors: ThemeColors) =>
  StyleSheet.create({
    container: {
      flex: 1,
      backgroundColor: colors.canvas,
    },
    webview: {
      flex: 1,
      backgroundColor: colors.surface,
    },
    headerButton: {
      width: 36,
      height: 36,
      alignItems: 'center',
      justifyContent: 'center',
    },
    headerButtonPressed: {
      opacity: 0.4,
    },
  });
