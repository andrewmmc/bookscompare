import { fireEvent, waitFor } from '@testing-library/react-native';
import type { ReactElement } from 'react';
import { Alert } from 'react-native';

import { FavouritesScreen } from './FavouritesScreen';
import { track } from '../../analytics';
import { renderWithProviders } from '../../test/test-utils';
import { setTestFold } from '../../test/reservedRegions';
import { setTestWindowSize, WIDE_WINDOW } from '../../test/windowSize';

const mockUseFavourites = jest.fn();
const mockMutate = jest.fn();
const mockRestoreMutate = jest.fn();
const mockClearMutate = jest.fn();
const mockShowActionSheet = jest.fn();

jest.mock('@expo/react-native-action-sheet', () => {
  const actual = jest.requireActual('@expo/react-native-action-sheet');
  return {
    ...actual,
    useActionSheet: () => ({ showActionSheetWithOptions: mockShowActionSheet }),
  };
});

jest.mock('../../analytics', () => ({
  track: jest.fn(),
}));

jest.mock('../../api/favourites', () => ({
  useFavourites: (...args: unknown[]) => mockUseFavourites(...args),
  useRemoveFavourite: () => ({ mutate: mockMutate }),
  useRestoreFavourite: () => ({ mutate: mockRestoreMutate }),
  useClearFavourites: () => ({ mutate: mockClearMutate }),
}));

describe('FavouritesScreen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockUseFavourites.mockReset();
    mockMutate.mockReset();
    mockRestoreMutate.mockReset();
    mockClearMutate.mockReset();
    mockShowActionSheet.mockReset();
    mockMutate.mockImplementation((_isbn: string, options?: { onSuccess?: () => void }) =>
      options?.onSuccess?.()
    );
  });

  it('shows empty state when there are no favourites', async () => {
    mockUseFavourites.mockReturnValue({ data: [], isLoading: false });

    const navigation = { navigate: jest.fn(), setOptions: jest.fn() };
    const screen = await renderWithProviders(
      <FavouritesScreen
        navigation={navigation as never}
        route={{ key: 'Favourites', name: 'Favourites', params: undefined } as never}
      />
    );

    expect(screen.getByText('還沒有收藏任何書')).toBeOnTheScreen();
  });

  it('renders favourites and navigates to SearchResult on tap', async () => {
    mockUseFavourites.mockReturnValue({
      data: [
        { isbn: '9789861336275', title: '我的最愛之書', addedAt: 2000 },
        { isbn: '9781402894626', title: '另一本書', addedAt: 1000 },
      ],
      isLoading: false,
    });

    const navigation = { navigate: jest.fn(), setOptions: jest.fn() };
    const screen = await renderWithProviders(
      <FavouritesScreen
        navigation={navigation as never}
        route={{ key: 'Favourites', name: 'Favourites', params: undefined } as never}
      />
    );

    expect(screen.getByText('我的最愛之書')).toBeOnTheScreen();
    expect(screen.getByText('另一本書')).toBeOnTheScreen();
    expect(screen.getByText('ISBN 9789861336275')).toBeOnTheScreen();

    await fireEvent.press(screen.getByText('我的最愛之書'));
    expect(navigation.navigate).toHaveBeenCalledWith('SearchResult', {
      isbn: '9789861336275',
    });
    expect(track).toHaveBeenCalledWith('favourites_open_book');
  });

  it('sorts by time and changes direction from the header menu', async () => {
    mockUseFavourites.mockReturnValue({
      data: [
        { isbn: '1', title: '較舊', addedAt: 1000 },
        { isbn: '2', title: '較新', addedAt: 2000 },
      ],
      isLoading: false,
    });
    const navigation = { navigate: jest.fn(), setOptions: jest.fn() };
    const screen = await renderWithProviders(
      <FavouritesScreen
        navigation={navigation as never}
        route={{ key: 'Favourites', name: 'Favourites', params: undefined } as never}
      />
    );

    expect(screen.getAllByText(/較新|較舊/).map((item) => item.props.children)).toEqual([
      '較新',
      '較舊',
    ]);

    const headerRight = (navigation.setOptions as jest.Mock).mock.calls.at(-1)?.[0]
      ?.headerRight as () => ReactElement;
    const header = await renderWithProviders(headerRight());
    mockShowActionSheet.mockImplementation(
      (_options: unknown, callback: (selectedIndex?: number) => void) => callback(1)
    );
    await fireEvent.press(header.getByLabelText('排序'));

    expect(mockShowActionSheet).toHaveBeenCalledWith(
      expect.objectContaining({
        title: '排序',
        options: ['✓ 最新優先', '最舊優先', '取消'],
        cancelButtonIndex: 2,
        userInterfaceStyle: 'light',
      }),
      expect.any(Function)
    );

    await waitFor(() =>
      expect(screen.getAllByText(/較新|較舊/).map((item) => item.props.children)).toEqual([
        '較舊',
        '較新',
      ])
    );
  });

  it('removes one favourite without confirmation', async () => {
    const favourite = { isbn: '9789861336275', title: '我的最愛之書', addedAt: 2000 };
    mockUseFavourites.mockReturnValue({ data: [favourite], isLoading: false });
    const alertSpy = jest.spyOn(Alert, 'alert').mockImplementation(() => {});
    const navigation = { navigate: jest.fn(), setOptions: jest.fn() };

    const screen = await renderWithProviders(
      <FavouritesScreen
        navigation={navigation as never}
        route={{ key: 'Favourites', name: 'Favourites', params: undefined } as never}
      />
    );

    await fireEvent.press(screen.getByLabelText('從收藏中移除'));

    expect(mockMutate).toHaveBeenCalledWith('9789861336275', expect.any(Object));
    expect(alertSpy).not.toHaveBeenCalled();
    expect(screen.getByText('已從收藏移除。搖動手機即可還原。')).toBeOnTheScreen();
    expect(navigation.setOptions).toHaveBeenCalledTimes(1);

    alertSpy.mockRestore();
  });

  it('confirms before clearing all favourites', async () => {
    mockUseFavourites.mockReturnValue({
      data: [{ isbn: '9789861336275', title: '我的最愛之書', addedAt: 2000 }],
      isLoading: false,
    });

    const alertSpy = jest.spyOn(Alert, 'alert').mockImplementation(() => {});
    const navigation = { navigate: jest.fn(), setOptions: jest.fn() };
    await renderWithProviders(
      <FavouritesScreen
        navigation={navigation as never}
        route={{ key: 'Favourites', name: 'Favourites', params: undefined } as never}
      />
    );

    const setOptions = navigation.setOptions as jest.Mock;
    const headerRight = setOptions.mock.calls.at(-1)?.[0]?.headerRight as
      (() => ReactElement<{ onPress: () => void }> | null) | undefined;
    expect(headerRight).toBeDefined();
    const headerNode = headerRight!();
    expect(headerNode).not.toBeNull();
    const header = await renderWithProviders(headerNode!);
    expect(header.getByLabelText('排序')).toBeOnTheScreen();
    await fireEvent.press(header.getByLabelText('全部清除'));

    expect(alertSpy).toHaveBeenCalledWith(
      '清除所有收藏？',
      '此動作無法復原，所有已收藏的書本都會被移除。',
      expect.any(Array)
    );

    const buttons = alertSpy.mock.calls[0]?.[2] as Array<{
      text: string;
      onPress?: () => void;
    }>;
    const confirm = buttons.find((b) => b.text === '全部清除');
    confirm?.onPress?.();
    expect(mockClearMutate).toHaveBeenCalled();
    expect(track).toHaveBeenCalledWith('favourites_click_clear_all');
    expect(track).toHaveBeenCalledWith('favourites_clear_all_confirm');

    alertSpy.mockRestore();
  });

  it('keeps sort enabled and disables clear-all when there are no favourites', async () => {
    mockUseFavourites.mockReturnValue({ data: [], isLoading: false });

    const navigation = { navigate: jest.fn(), setOptions: jest.fn() };
    await renderWithProviders(
      <FavouritesScreen
        navigation={navigation as never}
        route={{ key: 'Favourites', name: 'Favourites', params: undefined } as never}
      />
    );

    const setOptions = navigation.setOptions as jest.Mock;
    const headerRight = setOptions.mock.calls.at(-1)?.[0]?.headerRight as
      (() => ReactElement) | undefined;
    expect(headerRight).toBeDefined();
    const header = await renderWithProviders(headerRight!());
    expect(header.getByLabelText('排序')).toBeEnabled();
    expect(header.getByLabelText('全部清除')).toBeDisabled();
  });

  describe('adaptive layout', () => {
    const renderList = async (options?: Parameters<typeof renderWithProviders>[1]) => {
      mockUseFavourites.mockReturnValue({
        data: [
          { isbn: '9789861336275', title: '書一', addedAt: 4000 },
          { isbn: '9781402894626', title: '書二', addedAt: 3000 },
          { isbn: '9789573317241', title: '書三', addedAt: 2000 },
          { isbn: '9789571374062', title: '書四', addedAt: 1000 },
        ],
        isLoading: false,
      });
      const screen = await renderWithProviders(
        <FavouritesScreen
          navigation={{ navigate: jest.fn(), setOptions: jest.fn() } as never}
          route={{ key: 'Favourites', name: 'Favourites', params: undefined } as never}
        />,
        options
      );
      return screen.getByTestId('favourites-list');
    };

    it('keeps one column clear of a side rail on a phone-width window', async () => {
      const list = await renderList({ safeAreaInsets: { right: 84 } });

      expect(list.props.data).toHaveLength(4);
      expect(list.props.contentContainerStyle).toMatchObject({
        paddingLeft: 16,
        paddingRight: 100,
      });
    });

    it('lays entries out in two columns on a regular-width window', async () => {
      setTestWindowSize(WIDE_WINDOW);
      const list = await renderList();

      expect(list.props.data).toHaveLength(2);
    });

    it('keeps two columns on either side of an active fold', async () => {
      setTestWindowSize(WIDE_WINDOW);
      setTestFold();
      const list = await renderList();

      expect(list.props.data).toHaveLength(2);
      expect(list.props.contentContainerStyle).toMatchObject({ paddingLeft: 16, paddingRight: 16 });
    });

    it('uses a single column beside the fold when a side rail leaves too little room for two', async () => {
      setTestWindowSize(WIDE_WINDOW);
      setTestFold();
      const list = await renderList({ safeAreaInsets: { right: 200 } });

      expect(list.props.data).toHaveLength(4);
      expect(list.props.contentContainerStyle).toMatchObject({
        paddingLeft: 16,
        paddingRight: 486,
      });
    });
  });
});
