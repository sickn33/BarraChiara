# BarraChiara per macOS

[English](../README.md) · [Scarica i sorgenti della beta](https://github.com/sickn33/BarraChiara/releases/tag/v0.4.0-beta.1)

BarraChiara nasconde l’icona bianca che resta nella barra dei menu dopo aver disattivato le attività in tempo reale delle app selezionate. Quando compare un’app diversa prova a ripristinare la preferenza originale. Le segnalazioni di macOS possono arrivare in ritardo. Se usi l’icona per sapere quando qualcuno controlla il Mac, lasciala visibile.

## Installazione

La beta è destinata ai Mac Apple Silicon con macOS 27.3.x. Richiede gli strumenti a riga di comando di Apple. Per installarli esegui `xcode-select --install` e attendi la fine dell’installazione. L’interfaccia è in inglese.

Scarica ed estrai lo ZIP, apri il Terminale nella cartella estratta ed esegui `./install.sh`. In alternativa usa Git.

```sh
git clone --depth 1 --branch v0.4.0-beta.1 https://github.com/sickn33/BarraChiara.git
cd BarraChiara
./install.sh
open "$HOME/Applications/BarraChiara.app"
```

La compilazione avviene sul tuo Mac con firma locale. La beta non è notarizzata da Apple. L’installazione si ferma se trova già una copia nella cartella Applicazioni dell’utente.

## Configurazione e rimozione

1. Usa l’app che fa comparire l’indicatore. Per rimuovere anche il riquadro blu, apri **Impostazioni di Sistema → Privacy e sicurezza → System & App Protection Override**. Apri le informazioni dell’app e disattiva **Live Activities** solo se ti fidi.
2. Apri BarraChiara e controlla gli identificativi dell’app e del team. Se manca un’app, usala e riapri il pannello. Sono escluse le app prive di identificativi compatibili.
3. Seleziona le app desiderate e premi **Enable**. **Open at login** abilita l’avvio al primo accesso dopo un riavvio. Se macOS chiede l’accesso, seleziona solo il percorso indicato.
4. Un processo rimane attivo in background senza aggiungere icone. Per modificare la scelta, riapri BarraChiara. Con il pannello aperto la gestione è sospesa.
5. Per rimuoverla o aggiornarla scegli **Restore and Quit**. Se il ripristino riesce, sposta l’app nel Cestino. In caso di errore conserva l’app e il file `originale.plist`, ripristina l’accesso e riprova.

BarraChiara usa preferenze interne di macOS che possono cambiare. Non concedere accesso completo al disco. Evita di usare insieme due programmi che modificano lo stesso indicatore. [Dettagli tecnici e recupero](design.md).
