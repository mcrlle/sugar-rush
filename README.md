# Sugar Rush: protótipo (Godot 4.3+)

Hyper casual de criação de bolos para mobile (landscape, 1920x1080). Não tem Game Over: o objetivo é deixar o cliente satisfeito e fazer a confeitaria crescer.

## Como rodar
1. Abra o Godot 4.3 ou mais recente, clique em **Importar** e escolha `project.godot`.
2. Aperte **F5**. A cena principal já vem configurada (`scenes/Main.tscn`).
3. No desktop, o mouse funciona como toque (`emulate_touch_from_mouse`).

## Estrutura de pastas
```
SugarRush/
├─ project.godot              # 1920x1080, canvas_items + expand, landscape, autoloads, tema
├─ icon.svg
├─ data/ingredients/*.tres    # IngredientData: massas, coberturas e decorações
├─ scenes/
│  ├─ Main.tscn               # cena principal (UI + fluxo + drag por toque)
│  ├─ Cake.tscn               # CakeBuilder (área de montagem)
│  ├─ DecorationItem.tscn     # decoração arrastável
│  ├─ OrderUI.tscn            # comanda retrátil com checklist ao vivo
│  └─ ResultPopup.tscn        # avaliação (estrelas, nota, moedas)
├─ scripts/
│  ├─ main.gd
│  ├─ autoload/game_data.gd   # catálogo de ingredientes (autoload GameData)
│  ├─ autoload/game_state.gd  # moedas, reputação, save (autoload GameState)
│  ├─ data/ingredient_data.gd, order_data.gd, decoration_requirement.gd
│  ├─ systems/order_manager.gd, evaluation_system.gd
│  ├─ cake/cake_builder.gd, decoration_item.gd
│  └─ ui/order_ui.gd, ingredient_button.gd, customer_avatar.gd, star_rating.gd, result_popup.gd
└─ ui/theme.tres              # botões grandes, painéis arredondados
```

## Árvore de cenas
```
Main (Control, main.gd)
├─ Background (ColorRect)
├─ Counter (ColorRect)                        balcão decorativo
├─ TopBar (PanelContainer) > HBox
│  ├─ TitleLabel · Spacer
│  └─ %CoinsLabel · %ReputationLabel · %ServedLabel
├─ CakeArea (Control, âncoras responsivas)
│  └─ %Cake  [Cake.tscn]
├─ %OrderUI  [OrderUI.tscn]                   painel esquerdo
├─ ActionPanel (VBoxContainer)                coluna direita
│  └─ %UndoButton · %ClearButton · %DeliverButton
├─ BottomBar (PanelContainer) > VBox
│  ├─ Tabs (HBox): %BasesTab · %ToppingsTab · %DecorationsTab · %PaletteHint
│  └─ PaletteScroll (ScrollContainer) > %Palette (HBox de IngredientButton)
├─ %Toast (Label)
├─ %OrderManager (Node, order_manager.gd)
├─ %ResultPopup  [ResultPopup.tscn]
└─ %DragLayer (CanvasLayer 10)                decoração "fantasma" durante o arraste

Cake (Control, cake_builder.gd)             camadas/cobertura desenhadas em _draw()
├─ Decorations (Node2D)                       origem = centro da base do bolo
│  └─ DecorationItem × N
└─ HintLabel (Label)

DecorationItem (Node2D, decoration_item.gd) desenho por código conforme IngredientData.shape

OrderUI (PanelContainer, order_ui.gd)
└─ VBox
   ├─ Header (HBox): %CustomerAvatar · Names(Title, %CustomerName) · %ToggleButton
   └─ %Body: %RequestLabel · HSeparator · %RequirementsLabel (RichText) · %RewardLabel

ResultPopup (Control, result_popup.gd)
├─ Dim (ColorRect, bloqueia toques)
└─ Center > %Panel > VBox
   ├─ Header: %Avatar · Texts(%TitleLabel, %CommentLabel)
   └─ %Stars · %ScoreLabel · %ChecksLabel · %RewardLabel · %NextButton
```

## Configuração (já feita nos arquivos)
- **Autoloads** (Projeto > Configurações > Autoload): `GameData` → `scripts/autoload/game_data.gd`, `GameState` → `scripts/autoload/game_state.gd`. A ordem importa: GameData vem primeiro.
- **Display**: Viewport 1920x1080, Stretch Mode `canvas_items`, Aspect `expand`, Orientation `sensor_landscape`.
- **Input Devices > Pointing**: `Emulate Touch From Mouse` = ON (teste no desktop) e `Emulate Mouse From Touch` = ON (botões da UI no celular).
- **Renderer**: `gl_compatibility`, o mais compatível com Android/iOS.
- **Signals**: todos são conectados por código no `_ready()` (`main.gd`, `order_ui.gd`, `result_popup.gd`). Por isso nada se perde se uma cena for recriada no editor. Os principais:
  - `CakeBuilder.cake_changed` → `Main._on_cake_changed` (checklist, botões)
  - `CakeBuilder.layer_selection_changed` → `Main._on_layer_selection_changed`
  - `OrderManager.order_generated` → `Main._on_order_generated`
  - `ResultPopup.next_requested` → `Main._next_customer`
  - `GameState.stats_changed` → `Main._update_hud`
  - `IngredientButton.ingredient_pressed` / `ingredient_drag_started` → Main
- Para conectar pelo editor, selecione o nó, abra a aba **Nó > Sinais** e dê duplo clique no sinal para escolher o método.

## Controles
| Ação | Gesto |
|---|---|
| Empilhar camada | tocar numa massa (máximo de 5) |
| Trocar o sabor de uma camada | tocar na camada do bolo e depois em outra massa |
| Cobertura | tocar (tocar na mesma de novo remove) |
| Decorar | arrastar do botão até o bolo, ou tocar para colocar em lugar aleatório |
| Reposicionar | arrastar a decoração sobre o bolo |
| Remover decoração | arrastar para fora do bolo ou tocar 2x |
| Desfazer / Limpar | botões da direita (Limpar também pode ser desfeito) |

## Avaliação (EvaluationSystem)
- Quantidade de camadas: 15 pts. Sabores: 25. Cobertura: 25 (cobertura errada vale 20% disso). Decorações mínimas: 35, com crédito parcial.
- Cada decoração proibida (ex.: "SEM Velas") custa −15 pts.
- Decorações extras não penalizam: rendem até +8 moedas de bônus de criatividade.
- Estrelas: ≥90% = 5, ≥70% = 4, ≥50% = 3, ≥30% = 2, abaixo disso = 1. Com 5 estrelas o cliente dá +10 de gorjeta.
- Reputação: 5★ +3, 4★ +2, 3★ +1, 2★ 0, 1★ −1. A reputação desbloqueia ingredientes (`unlock_reputation`).
- A dificuldade sobe a cada 4 clientes: mais camadas, mais sabores, mais decorações e chance de decoração proibida.

## Adicionar conteúdo
- **Novo ingrediente**: clique com o botão direito em `data/ingredients/` > *Novo Recurso* > `IngredientData`. Preencha `id` (único), nome, categoria, cores, `shape` (para decorações) e `unlock_reputation`. Ele aparece sozinho na barra e nos pedidos.
- **Pedido fixo** (tutorial/história): crie um `OrderData` no Inspector e emita-o no lugar do gerado (`order_manager.current_order = ...`).
- **Arte final**: preencha `IngredientData.icon` e troque os `_draw()` por `Sprite2D`/`TextureRect`.
- **Zerar o progresso**: `GameState.reset_progress()` (o save fica em `user://sugar_rush_save.cfg`).
