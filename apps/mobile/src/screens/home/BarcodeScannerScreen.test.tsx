import { fireEvent } from '@testing-library/react-native';
import { Linking, StyleSheet } from 'react-native';

import { BarcodeScannerScreen } from './BarcodeScannerScreen';
import { i18n } from '../../i18n';
import { renderWithProviders } from '../../test/test-utils';
import { setTestFold } from '../../test/reservedRegions';
import { setTestWindowSize, WIDE_WINDOW } from '../../test/windowSize';

const mockUseCameraPermissions = jest.fn();
const mockTrack = jest.fn();

jest.mock('../../analytics', () => ({
  track: (...args: unknown[]) => mockTrack(...args),
}));

jest.mock('expo-camera', () => ({
  CameraView: ({
    onBarcodeScanned,
    style,
  }: {
    onBarcodeScanned?: (result: { data: string }) => void;
    style?: unknown;
  }) => {
    const { Pressable } = jest.requireActual('react-native');

    return (
      <Pressable
        testID="camera-view"
        style={style}
        onPress={(event?: { nativeEvent?: { data?: string } }) =>
          onBarcodeScanned?.({ data: event?.nativeEvent?.data ?? '9781402894626' })
        }
      />
    );
  },
  useCameraPermissions: (...args: unknown[]) => mockUseCameraPermissions(...args),
}));

function renderScanner(navigation: { replace?: jest.Mock; popTo?: jest.Mock }) {
  return renderWithProviders(
    <BarcodeScannerScreen
      navigation={navigation as never}
      route={{ key: 'BarcodeScanner', name: 'BarcodeScanner' } as never}
    />
  );
}

describe('BarcodeScannerScreen', () => {
  beforeEach(() => {
    mockTrack.mockClear();
    mockUseCameraPermissions.mockReset();
  });

  afterEach(() => {
    jest.restoreAllMocks();
  });

  it('navigates to results after a valid isbn scan', async () => {
    mockUseCameraPermissions.mockReturnValue([{ granted: true }, jest.fn()]);

    const navigation = { replace: jest.fn() };
    const screen = await renderScanner(navigation);

    await fireEvent.press(screen.getByTestId('camera-view'));

    expect(navigation.replace).toHaveBeenCalledWith('SearchResult', {
      isbn: '9781402894626',
    });
    expect(mockTrack).toHaveBeenCalledWith('barcode_scanner_valid_barcode', { isbnLength: 13 });
  });

  it('shows the scanned ISBN beside the search form on a two-pane window', async () => {
    setTestWindowSize(WIDE_WINDOW);
    mockUseCameraPermissions.mockReturnValue([{ granted: true }, jest.fn()]);

    const navigation = { replace: jest.fn(), popTo: jest.fn() };
    const screen = await renderScanner(navigation);

    await fireEvent.press(screen.getByTestId('camera-view'));

    expect(navigation.popTo).toHaveBeenCalledWith('index', { isbn: '9781402894626' });
    expect(navigation.replace).not.toHaveBeenCalled();
    screen.unmount();
  });

  it('shows a loading state while the permission is still resolving', async () => {
    mockUseCameraPermissions.mockReturnValue([null, jest.fn()]);

    const screen = await renderScanner({});

    expect(
      screen.getByText(i18n.t('scanner.permissionCheckingLabel', { ns: 'home' }))
    ).toBeTruthy();
    expect(screen.queryByTestId('camera-view')).toBeNull();
  });

  it('prompts to grant permission and requests it when the action is pressed', async () => {
    const requestPermission = jest.fn();
    mockUseCameraPermissions.mockReturnValue([
      { granted: false, canAskAgain: true },
      requestPermission,
    ]);

    const screen = await renderScanner({});

    expect(
      screen.getByText(i18n.t('scanner.permissionRequiredTitle', { ns: 'home' }))
    ).toBeTruthy();
    await fireEvent.press(
      screen.getByText(i18n.t('scanner.permissionRequiredAction', { ns: 'home' }))
    );

    expect(requestPermission).toHaveBeenCalledTimes(1);
  });

  it('opens settings when camera permission cannot be requested again', async () => {
    const requestPermission = jest.fn();
    const openSettings = jest.spyOn(Linking, 'openSettings').mockResolvedValue();
    mockUseCameraPermissions.mockReturnValue([
      { granted: false, canAskAgain: false },
      requestPermission,
    ]);

    const screen = await renderScanner({});

    await fireEvent.press(
      screen.getByText(i18n.t('scanner.permissionSettingsAction', { ns: 'home' }))
    );

    expect(openSettings).toHaveBeenCalledTimes(1);
    expect(requestPermission).not.toHaveBeenCalled();
  });

  it('ignores an invalid barcode without navigating', async () => {
    mockUseCameraPermissions.mockReturnValue([{ granted: true }, jest.fn()]);

    const navigation = { replace: jest.fn() };
    const screen = await renderScanner(navigation);

    await fireEvent.press(screen.getByTestId('camera-view'), {
      nativeEvent: { data: 'not-an-isbn' },
    });

    expect(navigation.replace).not.toHaveBeenCalled();
    expect(mockTrack).toHaveBeenCalledWith('barcode_scanner_invalid_barcode');
    expect(screen.getByText(i18n.t('scanner.invalidBarcode', { ns: 'home' }))).toBeTruthy();
  });

  describe('adaptive layout', () => {
    beforeEach(() => {
      mockUseCameraPermissions.mockReturnValue([{ granted: true }, jest.fn()]);
    });

    it('keeps the camera full-bleed but the scan frame clear of a side rail', async () => {
      const screen = await renderWithProviders(
        <BarcodeScannerScreen
          navigation={{} as never}
          route={{ key: 'BarcodeScanner', name: 'BarcodeScanner' } as never}
        />,
        { safeAreaInsets: { right: 84 } }
      );

      expect(StyleSheet.flatten(screen.getByTestId('camera-view').props.style)).toMatchObject({
        left: 0,
        right: 0,
      });
      expect(StyleSheet.flatten(screen.getByTestId('scanner-overlay').props.style)).toMatchObject({
        paddingLeft: 24,
        paddingRight: 108,
      });
    });

    it('keeps the camera preview and scan frame beside an active fold', async () => {
      setTestWindowSize(WIDE_WINDOW);
      setTestFold();
      const screen = await renderScanner({});

      expect(StyleSheet.flatten(screen.getByTestId('camera-view').props.style)).toMatchObject({
        left: 0,
        right: 470,
      });
      expect(StyleSheet.flatten(screen.getByTestId('scanner-overlay').props.style)).toMatchObject({
        paddingLeft: 24,
        paddingRight: 494,
      });
    });
  });
});
