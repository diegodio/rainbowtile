{{flutter_js}}
{{flutter_build_config}}

// Usa o CanvasKit que vem junto com o build, em vez de baixá-lo do gstatic.
_flutter.loader.load({
  config: { canvasKitBaseUrl: "canvaskit/" },
});
