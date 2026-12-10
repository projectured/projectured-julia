using ProjecturedPlatform.LinkModule: Url, UrlView

# The address of a page of the Julia site.
make_link_url_document_example() = Url("https://julialang.org/learning")

# The page of that address.
make_link_url_view_document_example() = UrlView(make_link_url_document_example())
