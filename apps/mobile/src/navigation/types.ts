export interface WebViewScreenParams {
  title: string;
  url: string;
  showOptions?: boolean;
}

export type SearchResultParams = { isbn: string } | { title: string };

export type SearchResultRoutes = {
  SearchResult: SearchResultParams;
  SearchWebView: WebViewScreenParams;
};

// Route names match the files under `src/app/`; each tab's first screen is its `index` route.
export type HomeStackParamList = SearchResultRoutes & {
  /** On a two-pane window, the search shown beside the form. */
  index: SearchResultParams | undefined;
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
