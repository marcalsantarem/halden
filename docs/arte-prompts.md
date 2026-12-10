# Prompts de arte (IA de imagem)

Fluxo em `modo_trabalho/Arte_dono.md`. Prompts em inglês; explicações em pt-BR.
Objetivo (T-013): gerar as vistas que faltam (costas e perfil direito) do protagonista e do infectado comum, no mesmo estilo e com o mesmo personagem das referências `art-source/raw/referencias/protagonista_ref_01.png` e `infectado_comum_ref_01.png`. A esquerda sai espelhada da direita (GDD 8.2), por isso só o perfil direito.

## Dicas para o dono

- **Anexe a referência** do personagem na IA (imagem de entrada / "image reference" / "character reference"), se ela permitir. É o que mais segura o mesmo rosto, roupa e cores.
- **Gere várias** (4 ou mais) e escolha a que mais bate com a referência: mesma roupa, mesmas cores, mesmos objetos nas mesmas mãos.
- **Prefira a folha de personagem** (P01/P05): as três vistas saem juntas e mais coerentes. Se a IA misturar as vistas, use os prompts separados.
- **Nomeie o arquivo** exatamente como na coluna "Arquivo" e envie no chat. Se houver mais de uma boa, numere `_02`, `_03`.
- Se o fundo vier com degradê, sombra ou "chão", peça de novo: o recorte depende do **magenta liso #FF00FF**.
- Confira as mãos: protagonista com **pistola na mão direita** dele e **lanterna na esquerda**; na vista de costas elas trocam de lado na imagem.

## Lista

| Nº | Personagem | Conteúdo | Arquivo | Fundo | Estado |
|---|---|---|---|---|---|
| P01 | Protagonista | Folha: frente, costas, perfil direito | `art-source/raw/protagonista/protagonista_folha_01.png` | Magenta #FF00FF | recebido |
| P02 | Protagonista | Costas (alternativa) | `art-source/raw/protagonista/protagonista_costas_01.png` | Magenta #FF00FF | a gerar |
| P03 | Protagonista | Perfil direito (alternativa) | `art-source/raw/protagonista/protagonista_perfil_01.png` | Magenta #FF00FF | a gerar |
| P04 | Protagonista | Opcional: 2 poses de caminhada de perfil | `art-source/raw/protagonista/protagonista_passos_01.png` | Magenta #FF00FF | a gerar |
| P05 | Infectado comum | Folha: frente, costas, perfil direito | `art-source/raw/infectado_comum/infectado_comum_folha_01.png` | Magenta #FF00FF | recebido |
| P06 | Infectado comum | Costas (alternativa) | `art-source/raw/infectado_comum/infectado_comum_costas_01.png` | Magenta #FF00FF | a gerar |
| P07 | Infectado comum | Perfil direito (alternativa) | `art-source/raw/infectado_comum/infectado_comum_perfil_01.png` | Magenta #FF00FF | a gerar |
| P08 | Infectado comum | Opcional: 2 poses de caminhada de perfil | `art-source/raw/infectado_comum/infectado_comum_passos_01.png` | Magenta #FF00FF | a gerar |

## Blocos fixos

Os prompts abaixo já trazem estes blocos colados. Não altere a descrição do personagem entre um prompt e outro: é ela que mantém a consistência.

**Estilo (igual para todos):**

```
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

**Protagonista (copiado de `protagonista_ref_01.png`):**

```
Character: adult man, early 30s, lean and tired, serious face, light skin, short messy dark brown hair with strands falling on the forehead. Worn olive green canvas field jacket, open in front, collar up, two chest flap pockets with small metal buttons, front zipper, sleeves reaching the wrists, dirt and brown stains. Plain dark charcoal gray t-shirt under the jacket. A brown leather crossbody strap from his left shoulder down to his right hip, with a metal buckle on the chest. Brown leather pistol holster on his right hip. Olive-brown canvas backpack on his back with two shoulder straps over the jacket, top flap visible above the shoulders. Dark olive-gray cargo pants with side cargo pockets on the thighs, dirty knees. Dark brown worn leather combat boots with laces. In his RIGHT hand a black semi-automatic pistol held low, pointing down. In his LEFT hand a black metal tactical flashlight held low, switched off, no light beam. Colors: olive green, charcoal gray, dark brown, muted skin tone; no red anywhere.
```

**Infectado comum (copiado de `infectado_comum_ref_01.png`):**

```
Character: infected male zombie, adult, hunched forward, shoulders slumped, head pushed forward, arms hanging long and slightly forward with clawed open fingers. Pale gray-green dead skin with dark purple veins, sunken face, dark rings around the eyes, small glowing red eyes, open mouth with dirty teeth and dark blood around it. Messy greasy dark brown hair, thin and stringy. Torn dark charcoal gray blazer jacket, open, ripped sleeves and frayed hem, holes showing skin, brown dirt and dark red blood stains. Under it a pale blue-gray V-neck shirt like a hospital scrub top with a small chest pocket, stained with dried blood. Faded blue jeans, torn at the right knee with skin showing, frayed cuffs, blood and dirt stains. Worn gray-beige shoes covered in dirt and blood. Empty hands, no weapon, no objects. Colors: charcoal gray, pale blue-gray, faded denim blue, gray-green skin, brown dirt; red ONLY for the eyes and blood.
```

## P01 — Protagonista, folha de personagem

```
Character turnaround sheet of the same single character in three views side by side in one row, left to right: front view, back view, right side profile view. All three aligned on the same baseline, same height, same scale, evenly spaced, not overlapping. Neutral standing idle pose, feet slightly apart, arms relaxed down along the body, holding the objects described. In the back view show the backpack fully, the pistol is now on the viewer's right and the flashlight on the viewer's left. In the side view the character faces right, the pistol hand is the near hand.
Character: adult man, early 30s, lean and tired, serious face, light skin, short messy dark brown hair with strands falling on the forehead. Worn olive green canvas field jacket, open in front, collar up, two chest flap pockets with small metal buttons, front zipper, sleeves reaching the wrists, dirt and brown stains. Plain dark charcoal gray t-shirt under the jacket. A brown leather crossbody strap from his left shoulder down to his right hip, with a metal buckle on the chest. Brown leather pistol holster on his right hip. Olive-brown canvas backpack on his back with two shoulder straps over the jacket, top flap visible above the shoulders. Dark olive-gray cargo pants with side cargo pockets on the thighs, dirty knees. Dark brown worn leather combat boots with laces. In his RIGHT hand a black semi-automatic pistol held low, pointing down. In his LEFT hand a black metal tactical flashlight held low, switched off, no light beam. Colors: olive green, charcoal gray, dark brown, muted skin tone; no red anywhere.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

## P02 — Protagonista, costas (alternativa)

```
Back view of the character, seen from behind, facing away from the camera, the face is not visible, only the back of the head and hair. Neutral standing idle pose, feet slightly apart, arms relaxed down. The backpack is fully visible with its top flap, straps and buckles. The pistol is in the hand on the viewer's right, the flashlight in the hand on the viewer's left, holster on the viewer's right hip.
Character: adult man, early 30s, lean and tired, serious face, light skin, short messy dark brown hair with strands falling on the forehead. Worn olive green canvas field jacket, open in front, collar up, two chest flap pockets with small metal buttons, front zipper, sleeves reaching the wrists, dirt and brown stains. Plain dark charcoal gray t-shirt under the jacket. A brown leather crossbody strap from his left shoulder down to his right hip, with a metal buckle on the chest. Brown leather pistol holster on his right hip. Olive-brown canvas backpack on his back with two shoulder straps over the jacket, top flap visible above the shoulders. Dark olive-gray cargo pants with side cargo pockets on the thighs, dirty knees. Dark brown worn leather combat boots with laces. In his RIGHT hand a black semi-automatic pistol held low, pointing down. In his LEFT hand a black metal tactical flashlight held low, switched off, no light beam. Colors: olive green, charcoal gray, dark brown, muted skin tone; no red anywhere.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

## P03 — Protagonista, perfil direito (alternativa)

```
Right side profile view of the character, facing right, body turned 90 degrees, one eye visible. Neutral standing idle pose, arms relaxed down. The near hand (his right hand) holds the pistol pointing down; the far hand with the flashlight is partly hidden behind the body. The backpack sticks out behind his back, the holster is visible on the near hip.
Character: adult man, early 30s, lean and tired, serious face, light skin, short messy dark brown hair with strands falling on the forehead. Worn olive green canvas field jacket, open in front, collar up, two chest flap pockets with small metal buttons, front zipper, sleeves reaching the wrists, dirt and brown stains. Plain dark charcoal gray t-shirt under the jacket. A brown leather crossbody strap from his left shoulder down to his right hip, with a metal buckle on the chest. Brown leather pistol holster on his right hip. Olive-brown canvas backpack on his back with two shoulder straps over the jacket, top flap visible above the shoulders. Dark olive-gray cargo pants with side cargo pockets on the thighs, dirty knees. Dark brown worn leather combat boots with laces. In his RIGHT hand a black semi-automatic pistol held low, pointing down. In his LEFT hand a black metal tactical flashlight held low, switched off, no light beam. Colors: olive green, charcoal gray, dark brown, muted skin tone; no red anywhere.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

## P04 — Protagonista, 2 poses de caminhada de perfil (opcional)

Ajuda a desenhar a animação de 4 quadros (passo aberto, passagem, passo aberto oposto, passagem).

```
Walk cycle reference, the same character twice side by side in one row, both in right side profile view facing right, same scale, same baseline, not overlapping. Left figure: contact pose, wide stride, front leg forward with heel down, back leg extended behind, arms swinging opposite to the legs. Right figure: passing pose, legs crossing under the body, one foot lifted, body slightly higher, arms close to the body. Same objects in the same hands in both poses, pistol pointing down, flashlight off.
Character: adult man, early 30s, lean and tired, serious face, light skin, short messy dark brown hair with strands falling on the forehead. Worn olive green canvas field jacket, open in front, collar up, two chest flap pockets with small metal buttons, front zipper, sleeves reaching the wrists, dirt and brown stains. Plain dark charcoal gray t-shirt under the jacket. A brown leather crossbody strap from his left shoulder down to his right hip, with a metal buckle on the chest. Brown leather pistol holster on his right hip. Olive-brown canvas backpack on his back with two shoulder straps over the jacket, top flap visible above the shoulders. Dark olive-gray cargo pants with side cargo pockets on the thighs, dirty knees. Dark brown worn leather combat boots with laces. In his RIGHT hand a black semi-automatic pistol held low, pointing down. In his LEFT hand a black metal tactical flashlight held low, switched off, no light beam. Colors: olive green, charcoal gray, dark brown, muted skin tone; no red anywhere.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

## P05 — Infectado comum, folha de personagem

```
Character turnaround sheet of the same single character in three views side by side in one row, left to right: front view, back view, right side profile view. All three aligned on the same baseline, same height, same scale, evenly spaced, not overlapping. Neutral idle pose, standing hunched, arms hanging. In the back view show the torn back of the blazer and the back of the head. In the side view the character faces right, with the hunched curved spine and head pushed forward clearly visible.
Character: infected male zombie, adult, hunched forward, shoulders slumped, head pushed forward, arms hanging long and slightly forward with clawed open fingers. Pale gray-green dead skin with dark purple veins, sunken face, dark rings around the eyes, small glowing red eyes, open mouth with dirty teeth and dark blood around it. Messy greasy dark brown hair, thin and stringy. Torn dark charcoal gray blazer jacket, open, ripped sleeves and frayed hem, holes showing skin, brown dirt and dark red blood stains. Under it a pale blue-gray V-neck shirt like a hospital scrub top with a small chest pocket, stained with dried blood. Faded blue jeans, torn at the right knee with skin showing, frayed cuffs, blood and dirt stains. Worn gray-beige shoes covered in dirt and blood. Empty hands, no weapon, no objects. Colors: charcoal gray, pale blue-gray, faded denim blue, gray-green skin, brown dirt; red ONLY for the eyes and blood.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

## P06 — Infectado comum, costas (alternativa)

```
Back view of the character, seen from behind, facing away from the camera, the face is not visible, only the back of the head with stringy hair. Neutral idle pose, standing hunched, arms hanging, clawed hands visible at the sides. Show the torn back of the blazer with rips, holes and blood stains, and the back of the jeans.
Character: infected male zombie, adult, hunched forward, shoulders slumped, head pushed forward, arms hanging long and slightly forward with clawed open fingers. Pale gray-green dead skin with dark purple veins, sunken face, dark rings around the eyes, small glowing red eyes, open mouth with dirty teeth and dark blood around it. Messy greasy dark brown hair, thin and stringy. Torn dark charcoal gray blazer jacket, open, ripped sleeves and frayed hem, holes showing skin, brown dirt and dark red blood stains. Under it a pale blue-gray V-neck shirt like a hospital scrub top with a small chest pocket, stained with dried blood. Faded blue jeans, torn at the right knee with skin showing, frayed cuffs, blood and dirt stains. Worn gray-beige shoes covered in dirt and blood. Empty hands, no weapon, no objects. Colors: charcoal gray, pale blue-gray, faded denim blue, gray-green skin, brown dirt; red ONLY for the eyes and blood.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

## P07 — Infectado comum, perfil direito (alternativa)

```
Right side profile view of the character, facing right, body turned 90 degrees, one glowing red eye visible. Neutral idle pose, hunched with curved spine, head pushed forward, arms hanging forward with clawed fingers. The torn knee of the jeans is on the near leg.
Character: infected male zombie, adult, hunched forward, shoulders slumped, head pushed forward, arms hanging long and slightly forward with clawed open fingers. Pale gray-green dead skin with dark purple veins, sunken face, dark rings around the eyes, small glowing red eyes, open mouth with dirty teeth and dark blood around it. Messy greasy dark brown hair, thin and stringy. Torn dark charcoal gray blazer jacket, open, ripped sleeves and frayed hem, holes showing skin, brown dirt and dark red blood stains. Under it a pale blue-gray V-neck shirt like a hospital scrub top with a small chest pocket, stained with dried blood. Faded blue jeans, torn at the right knee with skin showing, frayed cuffs, blood and dirt stains. Worn gray-beige shoes covered in dirt and blood. Empty hands, no weapon, no objects. Colors: charcoal gray, pale blue-gray, faded denim blue, gray-green skin, brown dirt; red ONLY for the eyes and blood.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```

## P08 — Infectado comum, 2 poses de caminhada de perfil (opcional)

Caminhada arrastada: passo curto e pesado, não uma marcha.

```
Walk cycle reference, the same character twice side by side in one row, both in right side profile view facing right, same scale, same baseline, not overlapping. Left figure: contact pose, shambling stride, front leg forward, back foot dragging behind with the toe on the ground, body leaning forward, arms hanging forward and swaying. Right figure: passing pose, legs crossing under the body, one foot barely lifted and dragging, shoulders dropped, head lolling forward. Slow heavy limping zombie walk, not a march.
Character: infected male zombie, adult, hunched forward, shoulders slumped, head pushed forward, arms hanging long and slightly forward with clawed open fingers. Pale gray-green dead skin with dark purple veins, sunken face, dark rings around the eyes, small glowing red eyes, open mouth with dirty teeth and dark blood around it. Messy greasy dark brown hair, thin and stringy. Torn dark charcoal gray blazer jacket, open, ripped sleeves and frayed hem, holes showing skin, brown dirt and dark red blood stains. Under it a pale blue-gray V-neck shirt like a hospital scrub top with a small chest pocket, stained with dried blood. Faded blue jeans, torn at the right knee with skin showing, frayed cuffs, blood and dirt stains. Worn gray-beige shoes covered in dirt and blood. Empty hands, no weapon, no objects. Colors: charcoal gray, pale blue-gray, faded denim blue, gray-green skin, brown dirt; red ONLY for the eyes and blood.
Detailed pixel art game sprite, survival horror, gritty muted cold palette, crisp hard pixel edges, dark outline around the whole figure, no anti-aliasing blur, no gradients on the background. Top-down 3/4 camera, seen from above at about 45 degrees, same camera and same scale in every view. Neutral even lighting, no rim light, no dramatic light. Full body visible, head to feet, centered. Flat solid pure magenta background #FF00FF, no floor, no ground shadow, no cast shadow, no vignette, no text, no labels, no watermark, no border. Square image 1:1.
```
