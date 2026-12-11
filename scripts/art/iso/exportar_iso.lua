-- Ashford: exporta o sprite iso aberto no Aseprite 1.3.x para o jogo (T-049, T-050).
-- Gera <nome>.png (grade de 16 colunas, por linhas; T-090: nenhum lado acima de 8192 px) + <nome>.json ("json-array", com tags e slices),
-- o formato que src/match/sprite_sheet.gd lê (pé = pivô do slice "pe"; tag com repetir 1
-- toca uma vez). Camadas com nome começando em "_" (ex.: _guia) ficam de fora.
-- O nome sai do .aseprite: protagonista_iso_48x48.aseprite -> protagonista_iso_48x48.png/.json,
-- que o jogo usa sem mudar código (iguais aos que gerar_iso.py grava).
-- Guia: docs/arte.md, seção "Isométrico".
--
-- Rodar: copie para a pasta de scripts do Aseprite e, com o .aseprite salvo e aberto,
-- Arquivo > Scripts > exportar_iso.
-- Destino: se o .aseprite estiver em art-source/iso/ do repositório, grava em
-- assets/sprites/iso/ (substitui a folha de mesmo nome); senão, na pasta do .aseprite.

local spr = app.activeSprite
if spr == nil then
  app.alert("Abra o sprite iso antes de exportar.")
  return
end
if spr.filename == "" or not app.fs.isFile(spr.filename) then
  app.alert("Salve o .aseprite antes de exportar.")
  return
end

if spr.width ~= 48 or spr.height ~= 48 then
  app.alert("O quadro iso é 48x48 (pé em 24,46); este sprite é " .. spr.width .. "x" .. spr.height .. ".")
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
    type = SpriteSheetType.ROWS,
    columns = 16,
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

-- meta.image só com o nome do arquivo (o jogo procura o PNG ao lado do JSON)
local function fixImageName()
  local f = io.open(json, "r")
  if f == nil then
    return
  end
  local text = f:read("a")
  f:close()
  local fixed = text:gsub('"image": "[^"]*"', '"image": "' .. name .. '.png"', 1)
  if fixed ~= text then
    f = io.open(json, "w")
    if f then
      f:write(fixed)
      f:close()
    end
  end
end

if okExport then
  pcall(fixImageName)
  app.alert("Exportado: " .. png)
else
  app.alert("Falha ao exportar: " .. tostring(err))
end
