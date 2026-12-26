<p align="center"><img src="docs/media/logo.png" width="96" alt="Logo do OmaLayer"></p>

<h1 align="center">OmaLayer</h1>

<p align="center"><b>Suas ideias, bem onde você precisa delas.</b><br>
Notas adesivas contextuais para o <a href="https://omarchy.org">Omarchy</a>. Uma nota pertence a um workspace, a um app ou a um projeto git, e aparece quando você chega lá.</p>

<p align="center"><a href="https://atomosdovini.github.io/omarchy-omalayer/">Site e demo interativa</a> · <a href="README.md">Read in English</a></p>

<p align="center"><img src="docs/media/demo.gif" alt="SUPER+N abre uma nota ligada ao repositório, código colado vira bloco de código, Esc recolhe na borda, trocar de workspace troca as notas, SUPER+ALT+O busca em todas"></p>

```sh
omarchy plugin add https://github.com/atomosdovini/omarchy-omalayer --enable
```

Aperte `SUPER + N` e comece a escrever.

Precisa do Omarchy 4.6 ou mais novo. Nenhum pacote extra: usa ferramentas que o Omarchy já traz (`jq`, `wl-clipboard`, `git`, `xdg-open`, `notify-send`).

## Por que mais um plugin de notas

A maioria dos post-its é uma pilha: todas as notas, em todas as telas, o tempo todo. O OmaLayer acrescenta o que falta, **onde a nota mora**:

| Uma nota pode morar… | Ela aparece… |
|---|---|
| **em todo lugar** | em todos os workspaces |
| num **workspace** | só nesse workspace, em qualquer monitor que o mostre |
| com **um app** | enquanto esse app está em foco (uma nota do Firefox, do Slack) |
| num **projeto git** | no workspace cujo terminal está nesse repositório, mesmo quando você vai para o navegador ou o editor |

Você não configura nada. Uma nota nova vai para o projeto git se o terminal em que você está fica dentro de um repositório, e para o workspace atual se não. Clique no selo no topo da nota (ou aperte `Ctrl + .`) para mudar: todo lugar → workspace → app → projeto.

## O que vem junto

- **Captura instantânea.** `SUPER + N` abre uma nota onde você está, já com o cursor. Fechou vazia, ela some: nada de entulho.
- **Abas magnéticas na borda.** `Esc` recolhe a nota numa aba pequena na borda mais próxima. Passe o mouse para ver o título (e o progresso do checklist), clique para abrir. Notas arrastadas grudam nas bordas.
- **Três jeitos de ficar** (menu `⋯`): *Flutuar* sobre as janelas (padrão), *Atrás*, no desktop por baixo das janelas, ou *Janela*, uma janela de verdade do Hyprland que entra no tiling, muda de workspace e aparece no alt-tab.
- **Markdown discreto.** Títulos, negrito e itálico, links, citações e listas. Checklists `- [ ]` que você marca com um clique (ou `Ctrl + Enter`). Blocos de código com cores e **cópia** em um clique.
- **Colar inteligente.** Cole código numa nota e ele vira um bloco de código. `Ctrl + Shift + V` cola como está.
- **Visão geral.** `SUPER + ALT + O` mostra todas as notas, agrupadas por onde moram, com busca instantânea. Enter vai para o workspace da nota e a abre. Notas apagadas ficam 30 dias em *Recently deleted*.
- **Dois visuais.** *Ink*, que segue as cores e a fonte do seu tema do Omarchy, e *Paper*, o post-it pastel clássico.
- **Widget na barra.** Mostra quantas notas há neste contexto. Clique para a visão geral, botão do meio para uma nota nova, botão direito para mostrar ou recolher as notas.

## Atalhos

| Teclas | O que faz |
|---|---|
| `SUPER + N` | Nova nota aqui |
| `SUPER + ALT + N` | Recolhe todas as notas daqui em abas, ou traz todas de volta (as fixadas *atrás* vêm para a frente até você terminar) |
| `SUPER + ALT + O` | Visão geral e busca |
| `Esc` | Para de editar e recolhe a nota na aba |
| `Ctrl + .` | Muda o contexto da nota |
| `Ctrl + Enter` | Marca ou desmarca o item do checklist sob o cursor |
| `Ctrl + Shift + Backspace` | Apaga a nota (vai para *Recently deleted*) |

O OmaLayer registra as teclas enquanto roda, e só as que estiverem livres. Se alguma já for sua, ele deixa quieta e registra no log qual foi. Nunca edita sua config do Hyprland. Para mudar ou desligar as teclas, veja [Configurações](#configurações).

## Suas notas são arquivos simples

Cada nota é um arquivo Markdown em `~/.local/share/omalayer/notes/` (arquivos comuns de até 256 KiB; links simbólicos são ignorados), com um cabeçalho curto dizendo onde ela mora e onde fica na tela. Edite no seu editor e a nota na tela atualiza. Faça backup, sincronize ou dê grep como quiser. Nada sai da sua máquina: sem conta, sem nuvem, sem telemetria.

Salva o tempo todo: num travamento, no máximo o último quarto de segundo de digitação fica em risco. A gravação é atômica. Se uma nota mudar no disco enquanto você digita nela, sua versão vale e a outra vira uma nota *conflict* separada, então nada se perde.

## Linha de comando

O plugin traz uma CLI pequena, útil para scripts e agentes de código:

```sh
ln -s ~/.config/omarchy/plugins/io.github.atomosdovini.omalayer/bin/omalayer ~/.local/bin/omalayer
```

```sh
omalayer new "Deploy depois do freeze das 15h"   # nota neste repositório (ou em todo lugar fora de um)
make test 2>&1 | tail -20 | omalayer new -       # pelo stdin
omalayer new --workspace 2 "Ligar pro banco"
omalayer new --app firefox "Revisar os PRs"
omalayer list
omalayer search freeze
omalayer rm <id>                                 # para a lixeira, guardada 30 dias
omalayer capture clipboard                       # ou: selection
omalayer export ~/backup-notas
omalayer import ~/notas-antigas
omalayer reload                                  # relê notas e configurações
```

`omalayer help` lista tudo. Notas criadas pela CLI aparecem na tela na hora e nunca roubam o foco do teclado.

## Configurações

Opcional. Crie `~/.config/omalayer/settings.json` com qualquer um destes e rode `omalayer reload`:

```json
{
  "look": "paper",
  "shortcuts": true,
  "keys": { "new": "SUPER + N", "toggle": "SUPER + ALT + N", "overview": "SUPER + ALT + O" },
  "fontSize": 13,
  "hideWhenFullscreen": true,
  "snap": 24
}
```

`look` é `ink` (segue seu tema) ou `paper`. Com `shortcuts` em `false`, nenhuma tecla é registrada: o widget da barra e a CLI continuam funcionando.

## Como o contexto é detectado

Tudo vem de eventos que o Hyprland já envia: troca de workspace, janela em foco e título das janelas. Sem polling e sem ler a tela.

- **Workspace e app** vêm direto do Hyprland. Com vários monitores no Omarchy, cada monitor numera os próprios workspaces, e as notas seguem a mesma numeração da barra.
- **Projeto git** vem da pasta do terminal em foco (pelo `omarchy-cmd-terminal-cwd` do próprio Omarchy, que lê o `/proc`). Funciona com os terminais do Omarchy (Alacritty, Ghostty, Kitty) e outros comuns. Editores e navegadores não são consultados: cada workspace lembra o último repositório do seu terminal.

## Limites honestos

- O Wayland não deixa um app ler a seleção de texto de outro diretamente. A captura de "texto selecionado" usa a seleção primária (o último texto que você destacou), que a maioria dos apps suporta.
- Uma nota em modo *Janela* é uma janela comum, então quem decide onde ela vai é o Hyprland. Depois de reiniciar, ela reabre no workspace atual.
- Prints e lembretes como tipos de nota estão planejados para uma próxima versão.

## Remover

```sh
omarchy plugin remove io.github.atomosdovini.omalayer
```

Suas notas ficam em `~/.local/share/omalayer/`. Para remover tudo, apague também `~/.config/omalayer/` (configurações), `~/.local/state/omalayer/` (projetos lembrados) e o link `~/.local/bin/omalayer`, se você criou.

## Contribuir

Bugs e pull requests são bem-vindos. Veja o [CONTRIBUTING.md](CONTRIBUTING.md) (em inglês).

## Licença

[MIT](LICENSE)
