enum ViewMode {
  list,
  grid;

  ViewMode get toggled => this == ViewMode.list ? ViewMode.grid : ViewMode.list;
}
