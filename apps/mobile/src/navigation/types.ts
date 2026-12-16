export type SearchResultParams = { isbn: string } | { title: string };

export interface WebViewScreenParams {
  title: string;
  url: string;
  showOptions?: boolean;
}

/** A store page shown beside the search result on a two-pane window. */
export interface HomePageParams {
  pageTitle: string;
  pageUrl: string;
}

export type SearchResultRoutes = {
  SearchResult: SearchResultParams;
  SearchWebView: WebViewScreenParams;
};

// Route names match the files under `src/app/`; each tab's first screen is its `index` route.
export type HomeStackParamList = SearchResultRoutes & {
  /**
   * On a two-pane window, the search shown beside the form, or beside a store page opened from it.
   * Flat, as Expo Router params must serialise to strings.
   */
  index: (SearchResultParams & Partial<HomePageParams>) | undefined;
  BarcodeScanner: undefined;
  History: undefined;
};

export type FavouritesStackParamList = SearchResultRoutes & {
  index: undefined;
};

export type AboutStackParamList = {
  index: undefined;
  Settings: undefined;
  LanguagePreferences: undefined;
  OpenLinksPreferences: undefined;
  ThemePreferences: undefined;
  StorePreferences: undefined;
  BookTypePreferences: undefined;
  AboutWebView: WebViewScreenParams;
};
