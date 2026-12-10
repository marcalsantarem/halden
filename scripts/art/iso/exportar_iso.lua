-- Ashford: exporta o sprite iso aberto no Aseprite 1.3.x para o jogo (T-049).
-- Gera <nome>.png (faixa horizontal) + <nome>.json ("json-array", com tags e slices),
-- o formato que src/match/sprite_sheet.gd lê. Camadas com nome começando em "_"
-- (ex.: _guia) ficam de fora. Guia: docs/arte.md, seção "Isométrico".
--
-- Rodar: copie para a pasta de scripts do Aseprite e, com o .aseprite salvo e aberto,
-- Arquivo > Scripts > exportar_iso.
-- Destino: se o .aseprite estiver em art-source/iso/ do repositório, grava em
-- assets/sprites/iso/ (substitui o provisório de mesmo nome); senão, na pasta do .aseprite.

local spr = app.activeSprite
if spr == nil then
  app.alert("Abra o sprite iso antes de exportar.")
  return
end
if spr.filename == "" or not app.fs.isFile(spr.filename) then
  app.alert("Salve o .aseprite antes de exportar.")
  return
end

local dir = app.fs.filePath(spr.filename)
local name = app.fs.fileTitle(spr.filename)
local assets = app.fs.normalizePath(app.fs.joinPath(dir, "..", "..", "assets", "sprites", "iso"))
local out = app.fs.isDirectory(assets) and assets or dir
local png = app.fs.joinPath(out, name .. ".png")
local json = app.fs.joinPath(out, name .. ".json")

local ok = app.alert {
  title = "Exportar sprite iso",
  text = { "Gravar:", png, json },
  buttons = { "Exportar", "Cancelar" },
}
if ok ~= 1 then
  return
end

-- esconde as camadas de apoio (nome com "_") e devolve como estavam depois
local hidden = {}
for _, layer in ipairs(spr.layers) do
  if layer.name:sub(1, 1) == "_" and layer.isVisible then
    layer.isVisible = false
    table.insert(hidden, layer)
  end
end

local okExport, err = pcall(function()
  app.command.ExportSpriteSheet {
    ui = false,
    askOverwrite = false,
    type = SpriteSheetType.HORIZONTAL,
    textureFilename = png,
    dataFilename = json,
    dataFormat = SpriteSheetDataFormat.JSON_ARRAY,
    borderPadding = 0,
    shapePadding = 0,
    innerPadding = 0,
    trim = false,
    trimSprite = false,
    ignoreEmpty = false,
    mergeDuplicates = false,
    splitLayers = false,
    splitTags = false,
    listLayers = false,
    listTags = true,
    listSlices = true,
    openGenerated = false,
  }
end)

for _, layer in ipairs(hidden) do
  layer.isVisible = true
end

if okExport then
  app.alert("Exportado: " .. png)
else
  app.alert("Falha ao exportar: " .. tostring(err))
end
