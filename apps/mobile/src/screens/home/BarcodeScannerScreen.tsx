import { useTranslation } from 'react-i18next';
import { BlurView } from 'expo-blur';
import { CameraView, useCameraPermissions } from 'expo-camera';
import { useState } from 'react';
import { Linking, StyleSheet, Text, View } from 'react-native';
import { Snackbar } from 'react-native-paper';

import { track } from '../../analytics';
import {
  usePaneMargins,
  useReadablePadding,
  useSplitPaneLayouts,
} from '../../layout/useAdaptiveLayout';
import { spacing } from '../../theme/spacing';
import { useTheme } from '../../theme/ThemeProvider';
import { typography } from '../../theme/typography';
import { EmptyState } from '../../components/EmptyState';
import { LoadingOverlay } from '../../components/LoadingOverlay';

import { isValidIsbn, normalizeIsbn } from '@bookscompare/contracts';
import type { BarcodeScanningResult } from 'expo-camera';
import type { NativeStackScreenProps } from 'expo-router';
import type { HomeStackParamList } from '../../navigation/types';

type Props = NativeStackScreenProps<HomeStackParamList, 'BarcodeScanner'>;

const FRAME_WIDTH = 280;
const FRAME_HEIGHT = 160;
const CORNER = 28;
const CORNER_THICKNESS = 4;

function CornerBracket({ style }: { style: object }) {
  return <View style={[styles.corner, style]} />;
}

export function BarcodeScannerScreen({ navigation }: Props) {
  const { t } = useTranslation('home');
  const { colors } = useTheme();
  const [permission, requestPermission] = useCameraPermissions();
  const [hasScanned, setHasScanned] = useState(false);
  const isSplit = useSplitPaneLayouts() !== null;
  const [invalidBarcodeVisible, setInvalidBarcodeVisible] = useState(false);
  const overlayPadding = useReadablePadding(spacing.lg);
  const snackbarPadding = useReadablePadding();
  // Keep the camera preview beside an active fold instead of splitting it across the hinge.
  const { marginLeft: previewLeft, marginRight: previewRight } = usePaneMargins();

  if (!permission) {
    return <LoadingOverlay label={t('home:scanner.permissionCheckingLabel')} />;
  }

  if (!permission.granted) {
    return (
      <EmptyState
        icon="camera"
        title={t('home:scanner.permissionRequiredTitle')}
        description={t('home:scanner.permissionRequiredDescription')}
        actionLabel={
          permission.canAskAgain
            ? t('home:scanner.permissionRequiredAction')
            : t('home:scanner.permissionSettingsAction')
        }
        onAction={() =>
          void (permission.canAskAgain ? requestPermission() : Linking.openSettings())
        }
        containerStyle={{ backgroundColor: colors.groupedBackground }}
      />
    );
  }

  return (
    <View style={styles.container}>
      <CameraView
        barcodeScannerSettings={{
          barcodeTypes: ['ean13', 'upc_a', 'code128', 'code39'],
        }}
        facing="back"
        onBarcodeScanned={
          hasScanned
            ? undefined
            : ({ data }: BarcodeScanningResult) => {
                const isbn = normalizeIsbn(data);

                if (!isValidIsbn(isbn)) {
                  track('barcode_scanner_invalid_barcode');
                  setInvalidBarcodeVisible(true);
                  return;
                }

                setHasScanned(true);
                track('barcode_scanner_valid_barcode', { isbnLength: isbn.length });
                if (isSplit) {
                  navigation.popTo('index', { isbn });
                } else {
                  navigation.replace('SearchResult', { isbn });
                }
              }
        }
        style={[StyleSheet.absoluteFill, { left: previewLeft, right: previewRight }]}
      />

      <View testID="scanner-overlay" style={[styles.overlay, overlayPadding]} pointerEvents="none">
        <View style={styles.helpPillWrapper}>
          <BlurView intensity={60} tint="dark" style={StyleSheet.absoluteFill} />
          <Text style={styles.helpText}>{t('home:scanner.helpText')}</Text>
        </View>

        <View style={styles.scanFrame}>
          <CornerBracket style={styles.cornerTopLeft} />
          <CornerBracket style={styles.cornerTopRight} />
          <CornerBracket style={styles.cornerBottomLeft} />
          <CornerBracket style={styles.cornerBottomRight} />
        </View>
      </View>
      <Snackbar
        visible={invalidBarcodeVisible}
        onDismiss={() => setInvalidBarcodeVisible(false)}
        duration={2500}
        wrapperStyle={snackbarPadding}
      >
        {t('home:scanner.invalidBarcode')}
      </Snackbar>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#000000',
  },
  overlay: {
    ...StyleSheet.absoluteFill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  helpPillWrapper: {
    overflow: 'hidden',
    borderRadius: 999,
    paddingHorizontal: spacing.md,
    paddingVertical: spacing.xs,
    marginBottom: spacing.xl,
  },
  helpText: {
    ...typography.subhead,
    color: '#ffffff',
    textAlign: 'center',
    fontWeight: '600',
  },
  scanFrame: {
    width: FRAME_WIDTH,
    maxWidth: '100%',
    height: FRAME_HEIGHT,
  },
  corner: {
    position: 'absolute',
    width: CORNER,
    height: CORNER,
    borderColor: '#ffffff',
  },
  cornerTopLeft: {
    top: 0,
    left: 0,
    borderTopWidth: CORNER_THICKNESS,
    borderLeftWidth: CORNER_THICKNESS,
    borderTopLeftRadius: 8,
  },
  cornerTopRight: {
    top: 0,
    right: 0,
    borderTopWidth: CORNER_THICKNESS,
    borderRightWidth: CORNER_THICKNESS,
    borderTopRightRadius: 8,
  },
  cornerBottomLeft: {
    bottom: 0,
    left: 0,
    borderBottomWidth: CORNER_THICKNESS,
    borderLeftWidth: CORNER_THICKNESS,
    borderBottomLeftRadius: 8,
  },
  cornerBottomRight: {
    bottom: 0,
    right: 0,
    borderBottomWidth: CORNER_THICKNESS,
    borderRightWidth: CORNER_THICKNESS,
    borderBottomRightRadius: 8,
  },
});
