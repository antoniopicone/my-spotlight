.pragma library

// Picks the freedesktop icon name Nautilus would show for a file or folder,
// so rows use the user's icon theme instead of a single generic glyph.

var FOLDERS = {
  desktop: "user-desktop", documents: "folder-documents", documenti: "folder-documents",
  downloads: "folder-download", download: "folder-download", scaricati: "folder-download",
  music: "folder-music", musica: "folder-music", pictures: "folder-pictures",
  immagini: "folder-pictures", videos: "folder-videos", video: "folder-videos",
  public: "folder-publicshare", pubblici: "folder-publicshare",
  templates: "folder-templates", modelli: "folder-templates"
}

var EXT = {}
function add(icon, list) {
  var items = list.split(" ")
  for (var i = 0; i < items.length; i++) EXT[items[i]] = icon
}
add("image-x-generic", "png jpg jpeg gif bmp webp avif tiff tif ico heic heif svg")
add("video-x-generic", "mp4 mkv avi mov webm wmv flv m4v mpg mpeg")
add("audio-x-generic", "mp3 flac wav ogg opus m4a aac wma aiff")
add("application-pdf", "pdf")
add("x-office-document", "doc docx odt rtf")
add("x-office-spreadsheet", "xls xlsx ods csv tsv")
add("x-office-presentation", "ppt pptx odp key")
add("package-x-generic", "zip tar gz tgz bz2 xz zst 7z rar deb rpm appimage flatpak snap")
add("application-x-iso", "iso img")
add("text-html", "html htm")
add("application-json", "json")
add("text-x-script", "sh bash zsh fish")
add("text-x-python", "py")
add("text-x-javascript", "js mjs cjs ts tsx jsx")
add("text-x-csrc", "c h")
add("text-x-c++src", "cpp cc cxx hpp")
add("text-x-java", "java")
add("text-x-rust", "rs")
add("text-x-go", "go")
add("text-x-markdown", "md markdown")
add("text-x-generic", "txt log conf cfg ini toml yaml yml xml qml css")
add("application-x-executable", "bin run exe")
add("font-x-generic", "ttf otf woff woff2")
add("application-epub+zip", "epub")

function iconName(name, isDir) {
  var n = String(name || "")
  if (isDir) return FOLDERS[n.toLowerCase()] || "folder"
  var dot = n.lastIndexOf(".")
  if (dot <= 0) return "text-x-generic"
  return EXT[n.slice(dot + 1).toLowerCase()] || "text-x-generic"
}
