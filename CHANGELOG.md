# Changelog

All notable changes to BearoundSDK for iOS will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed
- **Evento reenviado várias vezes depois de quedas de rede.** Quando a resposta de um envio se
  perdia, o SDK passava o envio para o upload em segundo plano do iOS, que pode esperar a rede
  voltar. Enquanto esse upload esperava, a fila de reenvio submetia o mesmo lote de novo a cada
  tentativa, e todas as cópias chegavam juntas quando a conectividade voltava. Agora um lote com
  envio pendente fica fora da fila de reenvio até esse envio terminar: sai da fila quando a
  entrega é confirmada e volta a ela se o envio falhar. Vale também para o upload deixado por uma
  execução anterior do app. Uma conexão que cai depois de o servidor receber o envio, mas antes
  da resposta, ainda pode gerar uma segunda cópia, porque o SDK não tem como saber que a
  primeira chegou.

### Added
- **Amostragem de permanência.** Ao entrar na cerca de um lugar configurado para isso, o SDK
  coleta uma série curta de posições novas enquanto a permanência dura, uma por envio, no ritmo
  definido para o lugar (`dwellSampling` na lista de lugares próximos ou na resposta do envio).
  Termina na saída da cerca, ao se afastar do lugar ou no fim do tempo definido. Limites no
  aparelho: intervalo mínimo de 30 s, no máximo 60 min por permanência, 8 por dia, nada com o
  Modo de Pouca Energia ligado ou com bateria em 20% ou menos fora da tomada. Usa os mesmos
  requisitos da detecção de visita (autorização **Sempre**, localização precisa, coleta de
  localização permitida) e o modo `location` em `UIBackgroundModes`, que o SDK já usa para
  beacons em segundo plano. Os envios usam `syncTrigger: "dwell"`. Nenhuma permissão nova e
  nenhuma mudança de API pública.

## [3.18.1] - 2026-12-29

### Fixed
- Ao voltar dos Ajustes do iOS ou responder ao pedido de autorização, o SDK atualiza a
  permissão de notificações informada nos próximos envios e relatórios de erro. A mudança
  vale tanto para ativar como para desativar as notificações, sem reiniciar o aplicativo.

## [3.18.0] - 2026-10-19

### Changed
- **Permanência mínima padrão de 5 para 2 min**, para lugares sem `minDwellMinutes`.
  Define a expiração da parada aberta pela cerca e a chegada e a partida por Wi-Fi.
  O valor do lugar, quando vier, continua prevalecendo.

## [3.17.0] - 2026-10-19

### Added
- **Entrega adaptativa de observações.** O SDK ajusta o ritmo de envio aos sinais de atividade
  e de proximidade disponíveis: perto de um beacon detectado, a presença é atualizada com mais
  frequência, dentro dos limites de execução do iOS. Só entra em vigor quando o servidor
  anuncia suporte; sem isso, a entrega segue como na 3.16.0. Ligada por padrão; desligue com
  `adaptiveSamplingEnabled: false` em `configure(...)` ou `SDKConfiguration`, o que também
  desliga a leitura de movimento. Regras de visita, encounters e preferências de coleta não
  mudam. Nenhuma permissão nova e nenhum background mode novo; chamadas existentes de
  `configure(...)` e `SDKConfiguration(...)` compilam sem mudança.
- **Sinal de movimento sem pedir permissão.** Se o app hospedeiro já declara
  `NSMotionUsageDescription` e o usuário já autorizou Movimento e Condicionamento, o SDK usa a
  atividade do iOS; o SDK nunca pede essa permissão. Sem ela, usa o acelerômetro, que não exige
  permissão: rajadas de até 3 s, no máximo uma a cada 30 s, só com o app em primeiro plano. As
  amostras brutas são classificadas no aparelho e descartadas. Novo switch
  `collectMotionSensors` (`DataCollectionPolicy.motionSensors`): `nil`, o padrão, acompanha
  `collectLocation || collectWifi`; `false` desliga as duas fontes.
- **Upload comprimido.** Os envios saem em gzip quando o servidor aceita; se ele recusar, o
  mesmo envio é repetido sem compressão.
- `diagnostics().adaptiveSampling` (`BeAroundSamplingDiagnostics`): modo em vigor (`legacy`
  enquanto o servidor não anuncia suporte), intervalos de envio e contadores de entrega.
- **Bloco `visit` no payload de visita**: `kind` (`arrival`/`departure`), `environmentId`
  (`null` numa parada de CLVisit), `source` (`fence`, `clvisit`, `wifi`) e `at` (epoch ms do
  fix). Opcional, no topo do payload, gravado com o evento no lote offline. Sai junto com
  `location` quando `collectLocation` está desligado.

### Changed
- **Fila offline.** Cada observação fica guardada com o payload original e é reenviada como
  foi capturada, só sob o mesmo business token que a capturou. Um dado cuja coleta foi
  desligada depois (`collectLocation`, `collectWifi`, `collectAdvertisingId`) sai do payload
  antes do reenvio. Lotes de versões antigas sem o contexto da captura deixam de ser reenviados
  com dados lidos na hora do reenvio.

### Removed
- **App Presence.** A funcionalidade sai do SDK e não volta. Foram removidos
  `configureAppPresence(_:)`, `getLastAppPresenceSnapshot()`, o callback
  `BeAroundSDKDelegate.didUpdateAppPresence(_:)`, todos os tipos `AppPresence*`
  (`AppPresenceConfiguration`, `AppPresenceTarget`, `AppPresenceSnapshot` e os demais), os
  códigos de erro `BearoundErrorCode.appPresenceInvalidConfiguration` e
  `BearoundErrorCode.appPresenceStorageUnavailable`, e o verificador de build
  `scripts/verify_app_presence_build.py`.
- **Migração.** Integrações que usavam essas APIs devem apagar as chamadas (inclusive a
  implementação de `didUpdateAppPresence(_:)`, que deixa de compilar) e as entradas de
  `LSApplicationQueriesSchemes` que adicionaram para essa funcionalidade.
- **Dados no aparelho.** No primeiro start, o SDK apaga o que a 3.16.x gravou para a
  funcionalidade: os registros em `Application Support/BeAroundSDK/AppPresence/` e a
  configuração salva. A limpeza é idempotente e roda a cada start.

### Fixed
- **Visita por GPS com a cerca armada e o aparelho já dentro.** O iOS só informa o estado
  `.inside` nesse caso, nunca uma entrada, e a chegada não saía. O estado agora vale como
  entrada, uma vez por estadia: reaberturas do app não duplicam a chegada.
- **Partida na saída da cerca.** As cercas de ambiente passam a avisar a saída, que fecha a
  parada aberta com a partida (posição da parada, hora da saída). O CLVisit continua de
  reserva, sem partida duplicada. A partida repete a precisão do fix da chegada. Cercas
  armadas por versão anterior são rearmadas uma vez. Nenhuma permissão nova.

## [3.16.0] - 2026-10-13

### Added
- **App Presence (opt-in, só local).** Verificação local da existência de um handler para uma
  lista curta de URL schemes que o integrador configura e declara no build
  (`LSApplicationQueriesSchemes`). Desligada por padrão, sem interface e sem permissão nova.
  O resultado vai apenas para o app integrador, por callback, e nunca entra no payload de
  beacon, na fila offline nem na telemetria de erros. Antes de usar, leia a seção "Store policy
  first" do README: a diretriz 5.1.2(iv) da App Store proíbe usar informação de apps instalados
  para analytics, publicidade ou marketing, e o SDK não concede nem implica aprovação da loja.

## [3.15.0] - 2026-10-09

### Changed
- Versão alinhada com o SDK Android 3.15.0, que passa a enviar os códigos de operadora do chip
  e da rede. No iOS não há mudança de comportamento: a Apple não expõe a operadora desde o
  iOS 16. Nenhuma permissão nova.

## [3.14.0] - 2026-09-30

### Added
- **Visita por Wi-Fi.** Nos lugares configurados para isso, o SDK também detecta a visita pela
  rede Wi-Fi em que o aparelho está conectado, e a reporta como evento `visit` comum.
- `diagnostics().wifiStatus`: `ready`, `notConnected`, `missingEntitlement` ou
  `locationNotAuthorized`. Exige o entitlement **Access WiFi Information** e localização
  Always; sem eles fica inerte, e o diagnóstico diz por quê.

### Changed
- `VisitEvent` passa a aceitar evento sem localização. Configurações e estado salvos pela
  3.13.0 continuam carregando. Nenhuma permissão nova.

## [3.13.0] - 2026-09-29

### Added
- **Push rico: imagem, duas imagens, carrossel e vídeo.** Um pod novo e separado,
  `BearoundSDKNotificationExtensions` (módulo próprio, mesma versão e mesma tag), para os
  targets de extensão do app hospedeiro. Ele traz `BearoundNotificationService` (uma
  Notification Service Extension) e `BearoundNotificationViewController` (uma Notification
  Content Extension), e não depende do core: só usa APIs seguras para extensão
  (`APPLICATION_EXTENSION_API_ONLY`), sem BLE, localização nem background modes. O
  hospedeiro cria os dois targets, põe `pod 'BearoundSDKNotificationExtensions'` nos
  **dois** e subclassifica as classes em uma linha cada, com
  `import BearoundSDKNotificationExtensions`. `pod 'BearoundSDK'` continua instalando
  exatamente o core, sem mudança.
  - **Por que um pod separado.** Com `use_frameworks!` dinâmico, o CocoaPods copia os
    frameworks das extensões para o `Frameworks/` do app. Se as extensões gerassem um
    módulo `BearoundSDK` (como subspecs do core), o último `BearoundSDK.framework` copiado
    sobrescreveria o do app, e o app fecharia ao abrir. Com módulo próprio isso não
    acontece, com ou sem `:linkage => :static`. O pod não tem subspecs de propósito: um
    subspec por target geraria duas variantes do mesmo framework, e uma extensão perderia
    a sua classe.
  - A Service Extension lê `bearound_rich` (contrato v1), baixa o card 0 (a capa, no
    PLAY) e o anexa à notificação. Com o marcador `bearound { d, tr }`, o download passa pelo
    tracker (`/v1/push:view?d=&r=&idx=`) e conta como visualização do card. A extensão do
    arquivo vem do `Content-Type` (com a assinatura dos bytes como reserva). WebP, HEIC e
    outros formatos que o `UNNotificationAttachment` não aceita são reduzidos pelo ImageIO
    direto do arquivo baixado (no máximo 2048 px no lado maior, nunca decodificados em
    resolução cheia) e recodificados como JPEG.
  - Imagens e vídeo precisam de `https`: o App Transport Security bloqueia `http` dentro das
    extensões. Um `mb` em `http` invalida o `bearound_rich`, um vídeo em `http` cai para a
    capa, e um `image_url` legado em `http` não é anexado. Os links de toque continuam
    aceitando `http(s)`.
  - O MP4 só é aceito com a assinatura `ftyp` nos bytes, mesmo quando o `Content-Type` diz
    `video/mp4`.
  - Os arquivos temporários da Service Extension são removidos: a capa quando o vídeo
    vence, o arquivo quando o anexo é recusado, e o que sobrar de notificações anteriores
    (mais de 5 minutos) na próxima execução.
  - Sem `bearound_rich`, a Service Extension anexa o `image_url` legado do topo do payload:
    a imagem de fallback passa a aparecer também nos pushes antigos.
  - **PLAY é vídeo de verdade.** A Service Extension baixa o MP4 do card (`u`, até 15 MB)
    para um arquivo `.mp4` temporário e o anexa com a dica de tipo MPEG-4 e miniatura em
    cerca de 1 s: ao expandir, o iOS toca o vídeo no player do sistema. O download é
    cancelado assim que o servidor anuncia, ou envia, mais que o limite, e tem prazo dentro
    do orçamento de tempo da extensão. A capa (`m`) é baixada em paralelo, sempre: pelo
    tracker, esse download é a visualização. Se o vídeo falhar, passar do limite ou não
    for MP4, a capa vira o anexo. Não há imagem parada com ícone de play em nenhum caso.
  - A Content Extension desenha os cards por código (sem storyboard) conforme a categoria:
    `BEAROUND_IMAGE`, `BEAROUND_TWO_IMAGES` (dois cards lado a lado com legenda) e
    `BEAROUND_CAROUSEL` (páginas horizontais com anterior/próximo, imagem carregada ao
    aparecer, até 5 MB, baixada para arquivo e decodificada reduzida; uma falha é tentada de
    novo quando o card volta à tela). A legenda segue o Dynamic Type, e a altura da
    notificação e a posição das setas são recalculadas quando o tamanho muda. Ela **não**
    declara `BEAROUND_PLAY`: se declarasse, esconderia o player nativo. O toque num card
    abre a URL: http(s) pelo clique do tracker com `idx`; deep link direto, só se o esquema
    estiver declarado no `CFBundleURLTypes` do app hospedeiro. Qualquer outro esquema, e o
    card sem URL, abrem o app, como um toque comum. A abertura só é contada depois que o
    iOS confirma que abriu o link. O toque numa notificação PLAY abre o app, e o hospedeiro
    decide o que fazer. Os ids ficam em
    `BearoundPushCategory`; a lista para o Info.plist da Content Extension é
    `BearoundPushCategory.contentExtension`.
  - Se o servidor não mandar `aps.category`, a Service Extension define a categoria a
    partir do `bearound_rich`, e o layout rico aparece mesmo assim.
  - Sem as extensões instaladas, o aparelho continua recebendo a notificação padrão.
- **`sdkVersion` no `userDevice`.** O bloco `userDevice` do payload leva sempre a versão
  nativa do SDK (até 32 caracteres), com ou sem push token, para o backend saber quais
  aparelhos já têm as extensões de push rico.
  Depois de uma atualização do SDK, o token é reenviado uma vez mesmo sem ter mudado: o
  `PushTokenStore` guarda a versão que acompanhou o último envio, e sem isso um aparelho
  atualizado continuaria marcado como antigo até o token rotacionar, o que pode nunca
  acontecer.

## [3.12.0] - 2026-09-28

### Fixed
- **O retry mantém o contexto capturado.** Lotes guardados offline passam a carregar a
  localização, o Wi-Fi, os dados do device e o `syncTrigger` do momento da captura. Antes o
  reenvio remontava esses dados na hora do retry e juntava lotes, então um evento reenviado
  chegava com a posição de quando a rede voltou. Lotes gravados por versões anteriores
  continuam sendo lidos. Eventos de visita nunca são descartados pelo limite da fila.

- **`whenInUse` não é um despertador, e o SDK tratava como se fosse.** O olho BLE tem um
  ciclo ocioso (espiada de 10 s a cada 5 min) que só é seguro porque o region monitoring
  acorda o app na entrada da região. O gate que decidia isso aceitava qualquer autorização
  de Location, inclusive `whenInUse`, com a qual o iOS **recusa** armar o monitoramento
  (`kCLErrorDomain` 4). Nessas instalações os dois olhos ficavam degradados ao mesmo tempo:
  sem acordar por região, e com o BLE ocioso esperando um acorde que nunca vinha. O gate
  agora é `hasLocationWaker()`: `authorizedAlways` **e** precisão total, o par exato que o
  iOS exige para `startMonitoring(for:)`. Fora disso o olho BLE fica contínuo.

  Efeito colateral aceito: em device com `whenInUse` o BLE passa a varrer continuamente
  enquanto o app estiver vivo. É mais bateria do que antes, e é o preço de detectar: antes
  a alternativa não era "menos bateria", era "quase nenhuma detecção".

- **O monitoramento negado vira erro tipado em vez de frase opaca.** `monitoringDidFailFor`
  com `kCLErrorDomain` 4 (`CLError.regionMonitoringDenied`) chegava ao app hospedeiro como
  `"A operação não pôde ser concluída. (kCLErrorDomain erro 4.)"`, localizado no idioma do
  device, sem nada estável para casar. Medido em campo (app de um cliente, iPhone XR, iOS 18.7.2),
  registrado como não-fatal e sem ação possível. Agora é re-embrulhado como
  `BeAroundSDK` / `BearoundErrorCode.regionMonitoringDenied` (11), com o status de
  autorização na mensagem e o erro original em `NSUnderlyingErrorKey`. Os demais erros do
  CoreLocation continuam passando intactos.

### Added
- **Detecção de visita por GPS.** Com autorização `Always` e precisão total, o SDK passa a
  detectar paradas também fora do alcance de beacon: combina `CLVisit` com regiões circulares
  nos ambientes mais próximos, que ele obtém do backend da Bearound em
  `GET {apiBaseURL}/sdk/places/nearby` e atualiza ao sair da cerca de atualização ou quando a
  lista expira (a última lista boa fica guardada se a consulta falhar). Cada parada gera dois
  eventos, chegada e saída, com `syncTrigger: "visit"`, `source: "gnss"` e o horário real do
  fix. Não há API nova: a detecção liga sozinha, o backend pode desligá-la por conta, e ela
  para no aparelho com `collectLocation: false` ou sem `Always`/precisão total. A detecção por
  beacon não muda.
- **Orçamento de regiões.** A detecção de visita usa no máximo 10 regiões de ambiente mais a
  cerca de atualização, sempre deixa 5 das 20 regiões do iOS livres para o app, e nunca para
  nem substitui regiões do app. O prefixo `bearound.visit.` é reservado ao SDK (ver README,
  "Monitored regions and the 20-region limit").
- **`BeAroundSDK.shared.detectionReadiness`**: o que esta instalação consegue de fato
  detectar, em um valor só: `full` (Sempre + precisão total: acorda o app até depois de
  force-quit), `backgroundBle` (sem despertador do CoreLocation, mas o app declara
  `bluetooth-central`: varre em background e o state restoration religa depois de um
  encerramento do sistema, não de um force-quit), `foregroundOnly` (só com o app aberto) e
  `blind` (nada consegue varrer). Cada caso traz um `explanation` pronto para log ou tela de
  suporte.

  Existe porque detecção no iOS não é booleano: depende de uma autorização de runtime e de
  um background mode de build time, e nenhum dos dois é do SDK. Ele pode pedir o primeiro e
  ler o segundo, então agora ele **nomeia o regime** em vez de deixar o app hospedeiro
  deduzir a partir de string de erro. A decisão é função pura
  (`BeAroundDetectionReadiness.evaluate`), testada na matriz inteira.

- `BeAroundDiagnostics` ganha `detectionReadiness` e `backgroundModes`; o `summary()` passa
  a mostrar as duas linhas. `backgroundModes` é o Info.plist do hospedeiro: sem
  `bluetooth-central` não há varredura em background nem state restoration, e isso não
  aparecia em lugar nenhum do diagnóstico.

- `BearoundErrorCode.regionMonitoringDenied` (11): o iOS recusou armar a região de beacon
  porque o app não tem `Always`. Não é crash nem transitório: o olho de Location fica fora
  do ar para aquela instalação até a autorização mudar.
- `BeAroundSDK.hasLocationWaker()` (internal): única fonte de verdade sobre existir ou não
  um despertador do CoreLocation. Um `regionMonitoringDenied` observado também derruba o
  ciclo ocioso na hora: a falha medida vale mais que a consulta de status, que pode dizer
  `authorizedAlways` enquanto o iOS recusa (Location Services desligado no device,
  restrição de MDM/Tempo de Uso).

## [3.11.0] - 2026-09-28

### Added
- **Medição de recebimento e abertura de push.** O SDK passa a reportar dois eventos por
  envio mensurável (marcador `bearound: { sid, d, tr }`) ao tracker da Bearound, em
  `GET {tr}/v1/push:received?d=` e `GET {tr}/v1/push:open?d=`, sem credencial (o `d` é o
  contexto de entrega que o backend selou para o aparelho): `received`, quando a notificação
  chega (reaproveita o `didReceiveRemoteNotification` já existente), e `opened`, quando o
  usuário toca nela. A abertura é detectada por um swizzle de
  `UNUserNotificationCenter.setDelegate:`, que remenda o delegate do host (ou instala um
  mínimo, se nenhum existir) sem alterar o comportamento padrão para pushes que não são do
  Bearound. Os eventos ficam numa fila persistida própria (separada da fila de beacons),
  com envio imediato best-effort, retry com backoff exponencial, limite de 200 itens / 7
  dias e desduplicação local por `(sid, tipo)`: sobrevive a um toque que reabre o app antes
  do `configure()`.
- Novas APIs públicas: `BeAroundSDK.shared.handleNotificationResponse(_:)`,
  `trackNotificationOpened(userInfo:)` e `trackNotificationReceived(userInfo:)`, para hosts
  que desativam o proxy automático (`BearoundAppDelegateProxyEnabled = NO`) ou para pontes
  (Expo/React Native) que precisam reportar manualmente.

## [3.10.0] - 2026-09-28

### Changed
- **O SDK deixa de levantar sozinho o prompt de App Tracking Transparency.** Até a 3.9.x,
  bastava declarar `NSUserTrackingUsageDescription` para o prompt aparecer logo depois do
  `configure()`. Agora quem decide quando (e se) pedir é o app integrador: ele chama
  `requestTrackingAuthorization()` no ponto do fluxo que escolher, ou usa o
  `ATTrackingManager` diretamente. O SDK apenas lê o status resultante e passa a reportar o
  IDFA quando autorizado.

  **Ação para quem dependia do prompt automático:** chamar
  `BeAroundSDK.shared.requestTrackingAuthorization()` com o app em primeiro plano. Sem essa
  chamada (ou uma equivalente do próprio app), o aparelho fica em `notDetermined` e o
  payload segue sem IDFA.

### Deprecated
- `configure(requestTrackingOnStart:)`: o parâmetro é ignorado e existe só para não quebrar
  a compilação de quem o passa. `SDKConfiguration.requestTrackingOnStart` foi removido, e o
  valor persistido pela 3.9.x é apagado no próximo `configure()`.

### Fixed
- **A janela de encontros não era reiniciada após o envio.** `snapshotEncounters()` não era
  destrutivo e `evictStalePeers` só rodava dentro do desvio de capacidade
  (`guard peers.count < maxTrackedPeers`, 64): um aparelho que vê um ou dois peers nunca
  chega lá. O agregado vivia enquanto o processo vivesse: cada payload repetia as leituras
  anteriores e `firstSeen` nunca avançava. Como um RPI rotaciona a cada 15 minutos, uma
  leitura repetida é irresolvível por construção.

  O método passa a se chamar `drainEncounters()`: emite uma janela por peer identificado,
  reinicia o acumulador e remove os peers ociosos incondicionalmente, fora do desvio de
  capacidade. `maxTrackedPeers` e `peerStaleEviction` não mudaram; o defeito era **onde** a
  remoção rodava. Um encontro que atravessa N sincronizações agora chega como N janelas
  adjacentes, o mesmo contrato que as estatísticas de beacon físico já têm.

  `hasFreshEncounters(since:)` passa a exigir `sampleCount > 0`: um peer já drenado ainda
  carrega o `lastSeen` antigo e abriria envios de encontro vazios.

  Corrigido de passagem: quando o desvio de capacidade liberava um slot, o código inseria um
  agregado vazio e retornava, descartando a própria amostra que abriu o slot.

- **Uma instância criada por relaunch em background não entrava na malha.** A malha só era
  iniciada pelo `startScanning()` público; `autoConfigureFromStorage()` iniciava o olho de
  beacon e nunca a malha, então o aparelho voltava escaneando beacons sem anunciar nem
  reconhecer peers; e, com `encounterMesh` nulo, o filtro de scan em background também saía
  sem o service UUID da malha. Os dois caminhos passam por
  `BluetoothManager.startScanSurfaces(bluetoothAuthorized:)`, que sobe o olho de beacon e a
  malha juntos sob a mesma condição de autorização de Bluetooth. Um único ponto de entrada,
  para que os dois caminhos não voltem a divergir.

  Estas correções estavam preparadas como 3.9.1, que não chegou a ser publicada.

## [3.9.0] - 2026-08-19

### Added
- **`configure()` ganha três interruptores de coleta**: `collectAdvertisingId`,
  `collectLocation` e `collectWifi` — todos com default `true`, então uma integração que não
  os mencione se comporta exatamente como antes. Servem ao app que coleta o IDFA, a
  localização ou o Wi-Fi para uso próprio e não quer compartilhá-los com a Bearound.

  Desligar significa **não coletar**, não "coletar e reter": o valor nunca é lido da
  plataforma. Com `collectAdvertisingId: false` o SDK também não levanta o prompt de App
  Tracking Transparency — nem no start, nem através de `requestTrackingAuthorization()`,
  que passa a apenas reportar o status atual (a resposta é única por instalação e não pode
  ser desfeita).

  | Desligado | Ausente do payload |
  |---|---|
  | `collectAdvertisingId` | `device.permissions.advertisingId`, `trackingAuthorization` |
  | `collectLocation` | bloco `location` no topo do envelope |
  | `collectWifi` | array `wifis`, `device.network.apId`, `device.network.wifiSSID` |

  `permissions.location` e `locationAccuracy` permanecem: descrevem a autorização concedida,
  não a posição, e o backend precisa deles para explicar dados ausentes.

  **A detecção de beacon não é afetada.** O region monitoring do CoreLocation é o mecanismo
  de acordar em background, não uma fonte de dado: com `collectLocation: false` o SDK
  continua acordando, fazendo ranging e reportando beacons — apenas para de dizer *onde* o
  aparelho estava. O relatório de scan vazio (`presenceHeartbeatInterval`) só reporta quando
  tem localização ou ponto de acesso para carregar, então com os dois desligados ele
  deliberadamente para de disparar.

  A escolha é persistida junto com o resto da configuração e reaplicada nos dois caminhos de
  relaunch em background — sem isso, um processo revivido pelo iOS voltaria coletando o sinal
  que o integrador desligou. Configurações gravadas por versões anteriores restauram tudo
  ligado, de modo que a base instalada não muda de comportamento.

### Changed
- Os campos `ssid` / `network.wifiSSID` deixam de ser documentados como transitórios: o
  backend os consome, e o nome da rede carrega informação que o `apId` (hash) não carrega.
  Continuam sendo dado pessoal e agora saem apenas enquanto a coleta de Wi-Fi estiver
  ligada. Nada muda no que é enviado.

## [3.8.2] - 2026-08-17

### Fixed
- **The iOS Bluetooth alert no longer pops up over other apps.** Both `CBCentralManager`
  instances — the scanner's and the throwaway one telemetry uses to snapshot the radio state —
  were created without `CBCentralManagerOptionShowPowerAlertKey`, which defaults to `true`.
  With the radio off or the Bluetooth permission denied, iOS answers that instantiation with
  its own alert ("… would like to use Bluetooth for new connections" / "turn on Bluetooth").
  Because the SDK wakes in the **background** (CoreBluetooth state restoration) and telemetry
  runs in the background too, that alert surfaced **on top of whatever app the user had open** —
  the host app's name showing up in an alert while the user was somewhere else entirely.
  Both managers now pass `ShowPowerAlert: false`, mirroring what `EncounterMeshManager` already
  did for its `CBPeripheralManager`. Nothing changes functionally: scanning stays gated on
  `state == .poweredOn` and authorization is still read from `CBCentralManager.authorization`,
  so a user with Bluetooth off or denied simply doesn't scan — silently, without the
  interruption. The first-time authorization prompt is a different mechanism and is unaffected.

## [3.8.1] - 2026-08-04

### Fixed
- **`encounter_mesh` and `presence_heartbeat` never reached the payload.** Both were stamped
  only while `syncTrigger` was still `"unknown"`, but the sync coordinator always writes the
  scheduling reason first — so on any coordinated sync the guard was false and the reason was
  dropped. Every encounter batch and every empty-scan report went out labelled
  `precision_high_timer`, indistinguishable from an ordinary sync, which defeats the point of
  the trigger. The reason is now **composed** with the scheduler's, in the format the
  coordinator already produces (`precision_high_timer+presence_heartbeat`): what woke the sync
  and what is actually going up are different facts and the wire needs both. No new field and
  no contract change — a payload that carried no explanation now carries one.

## [3.8.0] - 2026-08-04

### Added
- **Encounter layer — device-to-device BLE sightings.** The SDK now records nearby Bearound
  devices, not only beacons. Encounters ride along on every payload, and a device that sees
  peers with **no beacon in range** uploads them on their own (throttled to once a minute)
  instead of dropping them. Requires an ingest that accepts a beacon-less payload — deploy
  the backend before shipping this build.
- **Wi-Fi observations and device location in the `/ingest` payload.** Each sighting can
  now carry the access points visible at collection time (`wifis[]`, each with a hashed
  `apId`) plus the last known location, alongside the beacons. Both are omitted entirely
  when the host app lacks the permissions — an app that grants nothing sends exactly the
  payload it sent before. The SDK never requests an active location fix and never starts
  a Wi-Fi scan of its own; it reads what the platform already has.
- **A scan that finds nothing now reports in too.** Until now a device that saw no beacon
  and no peer stayed silent, and the backend could not tell "there was no coverage here"
  apart from "the app was not running". Those scans now upload the device's own location
  and the Wi-Fi around it, under the `presence_heartbeat` sync trigger. Throttled by the
  new `configure(presenceHeartbeatInterval:)` — **5 minutes** by default, accepted range
  1 minute to 1 hour, `0` to turn the report off. Only the upload is throttled; scanning is
  unchanged. Nothing is sent when there is neither a location fix nor an access point to
  report. Requires a backend that accepts this payload shape.
- **Advertising identifier (IDFA).** Reported as `device.permissions.advertisingId` while
  tracking is authorised, with `trackingAuthorization` always present so a refusal is
  distinguishable from a prompt that was never shown.

### Changed
- **The SDK now raises the App Tracking Transparency prompt itself.** Apps that declare
  `NSUserTrackingUsageDescription` no longer need to call
  `requestTrackingAuthorization()` — the prompt appears once, automatically, as soon as
  the app is active after `configure()`. Apps without that key are unaffected: no prompt,
  no IDFA, no behaviour change.
- `requestTrackingAuthorization()` remains public for apps that want to own the timing,
  via the new `configure(requestTrackingOnStart:)` opt-out (default `true`). The opt-out
  is persisted, so it survives background relaunches.

### Fixed
- **Background scan notifications reported beacons from an earlier detection.** The
  snapshot backing the notification was only written on the paths that found something,
  so a refresh that found nothing left the previous result in place — a device far from
  any beacon kept being notified about the beacons it had seen hours before. The snapshot
  is now reset at the start of every refresh and written on every terminal path.
- **Wi-Fi observations were never actually collected.** `wifis[]`, `device.network.apId`
  and `device.network.wifiSSID` shipped as code but arrived empty on every payload: the
  collector's cache is filled by a refresh call that nothing ever made. The refresh is now
  armed on each payload build, so the value lands from the following sync onwards.

## [3.7.0] - 2026-08-01

### Changed
- Version realignment: same content as 3.6.4, re-versioned so the iOS and Android
  SDKs share the 3.7 line (the cross-platform wrappers enforce MAJOR.MINOR
  alignment between the native SDKs they embed). Ships alongside Android 3.7.1.

## [3.6.4] - 2026-08-01

### Added
- **Configurable periodic background reconciliation** (`BGAppRefreshTask`): new
  `configure()` parameters `periodicReconciliationEnabled` (default true),
  `periodicReconciliationInterval` (default 20 min; accepted range 10 min–24 h)
  and `periodicScanDuration` (default 12s; clamped 3–15s so the ~30s task budget
  also fits the sync). Out-of-range values are clamped with a highlighted
  `os_log` warning — never silently, never a crash. Best effort by design: the
  interval is only a floor; iOS decides when (if) the task runs.
- Reconciliation policy inside the task: honors the host's intent (after
  `stopScanning()` it only drains pending data), skips new scan windows in Low
  Power Mode and serious/critical thermal state, and short-circuits when data is
  already collected.

### Fixed
- **Hardening (25 audit findings across two rounds).** Highlights:
  - Background upload tasks carry their persisted batch ids (`taskDescription`)
    so uploads that outlive the process are reconciled on relaunch — no more
    duplicate re-sends after a background delivery.
  - Background URLSession event handler is stored before SDK restoration (and a
    new flag covers events finishing before the handler arrives) — the system
    completion assertion can no longer leak.
  - The background session is created in `init` instead of `lazy` (two racing
    threads could create two sessions with the same identifier).
  - Retry drain classifies permanent HTTP rejections (400/401/403/404/413/422):
    a poison batch is isolated in single-batch mode and quarantined instead of
    blocking the whole queue for 7 days.
  - `collectedBeacons` is bounded again — synced beacons now expire 30s after
    delivery (the previously-referenced delayed cleanup no longer existed).
  - CoreLocation health timers hop to the main thread before driving the
    manager; `metadataCache`/`trackedBeacons` cross-queue access is confined;
    `stopScanning` clears the power-recovery resume flag.
  - Crash telemetry writes an envelope to disk and uploads on next launch (the
    in-handler synchronous POST never completed); push token heartbeat fixed
    (`markSent` now records the exact token sent); `coldStart` is true only for
    the process's first payload; region-monitoring failures are surfaced via
    `monitoringDidFailFor`; foreground state is corrected on cold start.

## [3.6.3] - 2026-07-31

Field-validated on an iPhone 17 Pro Max (iOS 27 beta) against the live ingest: foreground launch→backend in 14s, continuous seconds-level delivery for 3+ minutes in background, and a terminated wake (silent push) whose scan delivered in the same second — against the device-matrix baseline of 3-5 minutes (worst case: 20 minutes collecting without sending).

### Fixed

- **Background detections now deliver in seconds, not minutes** (device-matrix top-5 #1). Uploads STARTED in background on a background `URLSession` are treated as discretionary by iOS — deferred for minutes, delivered "when the app opens" — regardless of `isDiscretionary = false`. Every ingest call site now uses `.immediateFirst` delivery: a short-timeout plain-session attempt inside the execution window the sync already holds, with the background session strictly as the transport-failure fallback (HTTP errors are final on either path; persist-before-send still guarantees eventual delivery). PRs #51/#52 landed this at two overlapping layers; #53 reconciled them into the single `DeliveryPath` design.
- **A stuck upload froze the whole ingest pipeline**: `isSyncing` only returned to false inside the upload completion — which, for a deferred background-session upload of a suspended process, may only arrive when the app runs again. A 45s generation-guarded watchdog now releases the lock (the persisted batch keeps the in-flight payload safe).
- **BGTask/silent-push handlers returned their execution window right after STARTING the sync** — iOS could suspend the process with the POST in flight. `performBackgroundSync` now parks a waiter and completes only when the upload settles (20s cap).
- **Entering foreground now requests an immediate flush** (previously: first timer tick +15/60s) — also drains the persisted retry queue.
- **`BeAroundSDK.version` reported the HOST APP's version under static linking.** The getter read `CFBundleShortVersionString` via `Bundle(for:)`, which resolves to the app bundle when the SDK is statically linked (the CocoaPods default in React Native hosts) — showing "1.0" on screen and polluting the `sdk.version` field of every ingest/error-telemetry payload from those hosts. Resolution is now automatic in cascade: dynamic framework bundle → the pod's CocoaPods-stamped resource bundle (correct under static linking, no manual bump) → compiled constant as last resort, with a release-CI check keeping the constant honest against the tag.
- **Privacy manifest now actually ships.** `PrivacyInfo.xcprivacy` existed in the repo but was never delivered by the podspec; it now ships via the `BearoundSDKPrivacy` resource bundle (Apple requirement for source pods), which doubles as the automatic version carrier above.

## [3.6.2] - 2026-07-25

Field-validated on an iPhone 17 Pro Max in the strictest profile (Location-only, Bluetooth denied, beacon at 1 m): stable zone presence with zero false exits, detection-driven sync, and the process surviving background/locked-screen from a cold relaunch.

### Fixed

- **Kernel region exits are candidates, not verdicts (exit hysteresis)**: with sparse background listen windows the kernel loses the iBeacon frame for minutes with the beacon right there (bench: 6 exits in 12 min at −59..−70 dBm, re-enter 1-3 s later). An exit arriving within 60 s of beacon evidence — from either eye (CL ranging sample or BLE sighting) — now triggers a state re-determination with a 12 s confirmation window; the re-enter cancels it before anything reaches the host. Real exits are untouched.
- **Cold boot no longer starves**: the relaunch window assertion opens at auto-configure (first instant of a background relaunch), and `CLRegionState.unknown` schedules up to 3 state re-requests — previously the CL answered "unknown", nothing re-asked, and iOS reaped the idle process in ~10 s before the state ever resolved.
- **BLE silence never overrides the Location eye (cross-eye rule)**: 300 s without a BLE callback only produces a zone exit in the foreground BLE-only profile (no stronger eye to consult, explicitly estimated); with CL reporting inside — or in background, where iOS coalesces advertisements — it emits a `BLE_VISIBILITY_STALE` diagnostic and preserves the zone.
- **Coordinated sync (single funnel)**: every hot trigger goes through `requestSync(reason:)` on one serial queue. A request landing during an in-flight upload is queued and fired right after (previously **dropped**); timer and detection no longer double-upload seconds apart; the debounce only counts when an upload actually starts; the background-task assertion is acquired only when there is a real batch.
- **Detection-driven sync for the CoreLocation path**: only the BLE path requested a sync on detection — Location-only waited for the 15 s precision timer (field: enter with samples flowing and no upload for 40 s). A pending CL sample now hits the coordinator like BLE does.
- **Background-upload orphan reconciliation**: a retry-drain upload finishing after a process relaunch (in-memory completion gone) now removes its delivered batches via `taskDescription` ids instead of leaving them to be re-sent as duplicates; the live-completion path is untouched.
- **Retry drain is id-addressed** (`loadOldestBatchesWithIds`/`removeBatches(ids:)`): the removed set is exactly the sent set — the old load-N/remove-oldest-N pair could drop an unsent batch under concurrency.
- **Persistent network monitor**: one `NWPathMonitor` snapshot replaces a fresh monitor + 500 ms semaphore block on every sync.
- **README**: "force-quit survival" renamed to *terminated-app detection*, with a new platform-guarantees section (background coalescing, no seconds-SLA, `earliestBeginDate` is a floor, force-quit is not a guaranteed relaunch).
- **Sync cadence**: foreground fast-path floor of 5 s for *dirty* samples (≥5 s elapsed AND |ΔRSSI| ≥ 3, or battery/metadata changed) with the precision timer as fallback; background batches each real wake into a 1 s window and uploads once. Unchanged samples stay under the 60 s per-beacon re-report (sampling model kept; steady-state volume ~4× lower).

- **`CLRegionState.unknown` no longer treated as a region exit** — it means "not determined yet", not "outside". Routing it through the exit handler produced the field-observed exit→enter pairs within the same second.
- **BLE silence in background no longer fabricates a zone exit**: iOS coalesces repeated advertisements and stretches scan intervals while backgrounded, so 300 s without a callback is visibility loss, not absence. Background silence now emits a diagnostic (`BLE_VISIBILITY_STALE`) and preserves the zone; the foreground exit (where the nil-filter scan delivers everything) still works.
- **`stopScanning()` no longer emits a presence exit** — "scanner off" (lifecycle) and "user left" (presence) are different facts and no longer share a callback.
- **Removed the 10 s tracked-snapshot purge and the 10 s post-sync removal** that together recreated every parked beacon as "new and unsynced" on each background wake — the cause of a device parked next to one beacon emitting an event on every cycle. Samples now re-report at most **once per 60 s per beacon** (Android parity), cutting steady-state volume ~4× with the per-sample ingest contract unchanged.
- **Location-only profile now syncs end-to-end**: presence samples with `rssi=0` (iOS withholds the measurement without app Bluetooth permission) were accepted at the door and silently dropped by four downstream `rssi != 0` filters. CoreLocation-sourced samples now pass.
- **Bluetooth off→on no longer leaves the scan dead**: powering off mid-scan sets a resume marker; power recovery restarts the scan automatically.
- **CL-only fallback now has a symmetric off-path** (`RangingOwner`): when Bluetooth becomes usable again, ranging started by the fallback stops and tracking returns to the BLE eye — no more orphan CoreLocation ranging.
- **Cold-relaunch ranging no longer races auto-configure**: the relaunch is marked explicitly instead of inferred from `!isScanning`, so the 25 s seeding ranging and the relaunch window task always run.
- **Removed the pseudo-duty-cycle** (un-cancellable `asyncAfter` chains that kept firing after `stopScanning()`); MEDIUM/LOW use the continuous registered scan + sync timer, same doctrine as HIGH.
- **BGTask scheduling is idempotent** (pending request cancelled before submit) and logs no longer promise execution times (`earliestBeginDate` is a floor; iOS decides).
- Location authorization granted after start now re-arms region monitoring immediately.

## [3.6.1] - 2026-07-24

### Fixed

- **Background beacon detection was structurally dead for the BLE eye**: iOS silently discards CoreBluetooth scan results while the app is backgrounded when the scan filter is `nil`. The scan now uses a state-dependent filter — `nil` in foreground (maximum capture, matches Service-Data-only beacons, firmware ≤ v5) and `[0xBEAD]` in background (the only mode iOS delivers in background; requires firmware v6+, which announces 0xBEAD in the advertised Service UUID list). With ≤ v5 beacons the background filter matches nothing — exactly what `nil` delivered, so no regression — and v6 beacons light up continuous background detection. The specific filter is also what CBCentralManager state restoration re-registers after a relaunch. The scan re-registers on every foreground/background transition.

### Changed

- Version jumps to 3.6.1 to keep the iOS/Android native MAJOR.MINOR line aligned (Android is on 3.6.x), as required by the React Native wrapper's version check.

## [3.5.1] - 2026-07-22

### Changed

- **Version-alignment release — no code changes.** Keeps the native SDKs in lockstep with Android v3.5.1 (scan-reliability + host-list fixes, Android-only), as required by the React Native wrapper's native-version alignment check. The iOS SDK is byte-for-byte identical to 3.5.0 apart from the version number.

## [3.5.0] - 2026-07-14

### Fixed

- **fix(sdk): scan volta a detectar** — `withServices: nil` + match do beacon pelo Service Data `0xBEAD` em `parseBeadServiceData`. Restaura a regressão introduzida na v2.3.2 (o filtro `withServices: [0xBEAD]` casa a lista de Service UUIDs anunciada, mas os beacons Bearound carregam o `0xBEAD` só no Service **Data** — o filtro descartava exatamente os beacons alvo e `didDiscover` nunca disparava). Validado em device.

### Added

- **feat(example): BeAroundScan exibe notificações em foreground** — `UNUserNotificationCenterDelegate.willPresent → [.banner, .list, .sound]`; sem o delegate o iOS suprime o banner (alert push e notificações locais) com o app ativo. Validado em device (alert push com o app aberto aparece).
- Versão **3.5.0** alinhada em lockstep com o SDK Android 3.5.0 (que estreia o silent-push wake-up — feature Android-side; no iOS o silent push já existia).

## [3.4.5] - 2026-07-04

### Added

- **First-party error telemetry (`ErrorReporter`).** New isolated module `BearoundSDK/Telemetry/ErrorReporter.swift` that ships SDK-internal errors and uncaught `NSException`s (raised inside our library) to `POST https://ingest.bearound.io/sdk-errors`, at parity with the Android `io.bearound.sdk.telemetry.ErrorReporter`. Installed idempotently from `configure(...)` and from `autoConfigureFromStorage()` (covers background relaunch). Behavior mirrors Android's "golden rules": (1) never throws / never breaks the host / never hijacks the app's crash handler; (2) only reports errors that ORIGINATE in our library, never the host app's — the uncaught path attributes ownership by the **first application image** in `callStackSymbols` (skipping Apple runtime/framework images), so a host crash that merely passes *through* an SDK callback (the app's own image on top, ours below) is never captured; (3) the `NSSetUncaughtExceptionHandler` is **always chained** — the previously installed handler (Crashlytics/Sentry/host) is captured before installing and always delegated to; (4) fire-and-forget with a 20/hour rate limit + 5-minute dedupe (SHA-256 of `platform|context|firstStackLine|type`) and an 8000-char stack cap; (5) an own ephemeral `URLSession` with a 5s timeout, never the beacon-upload background session; (6) public opt-out `BeAroundSDK.shared.setErrorReportingEnabled(_:)`, default ON. Internal error sites (`beaconManager.onError`, device `register` failure, `syncBeacons` / `drainRetryQueue` failures, and `startScanning` guard errors) now also call `ErrorReporter.shared.report(_:context:)` alongside the existing `DiagnosticsStore.recordError`. Normal operational `APIClient` network errors are intentionally **not** reported. The device snapshot reuses `DeviceInfoCollector.collectDeviceInfo(...)` and adds per-platform `permissions` (bluetooth / locationWhenInUse / fineLocation / locationAlways / notifications) and `systemState` (bluetoothPoweredOn / locationServicesEnabled / notificationsEnabled), each probe guarded so a failing probe is simply omitted. **Not** installed: POSIX signal handlers (SIGABRT/SIGSEGV/…) — see README "Error telemetry" for the trade-off. 100% additive; no existing behavior changed.
- **`BearoundErrorCode` — public error codes.** The 7 raw `NSError` codes the SDK emits via `didFailWithError` are now exposed as a public `BearoundErrorCode` enum (raw values unchanged), so integrators can branch on `notConfigured` / `noScanAuthorization` / … instead of magic numbers.
- **Richer `diagnostics()`.** Adds runtime state — `authorizationStatus`, `bluetoothState`, `backgroundRefreshStatus`, `backgroundTasksRegistered` — so support can triage "not detecting" remotely (parity with the Android `diagnostics()`).

### Fixed

- **Uncatchable crash when the host lacks `bluetooth-central` in `UIBackgroundModes`.** `CBCentralManager` was always created with `CBCentralManagerOptionRestoreIdentifierKey`; without the background mode CoreBluetooth raises `NSInvalidArgumentException` (uncatchable from Swift) on the first `startScanning()`. The restore identifier is now gated on the host's Info.plist — no background mode → no state restoration, foreground scanning unaffected, no crash. Doctrine: the SDK may fail silently, never crash the host.
- **APNs token lost on cold launch under Flutter / React Native.** The push-token swizzle was only installed inside `configure(...)`, which the bridges call late — a cold-launch token registered before that was dropped. The swizzle is now installed early in `registerBackgroundTasks()` (called from `didFinishLaunching`), so the token is captured regardless of when `configure` runs.
- **Register / sync failures now surface to the host.** Device `register` and `syncBeacons` failures were only `NSLog`'d — an integrator with a bad token or an offline device saw scanning "succeed" while the device never appeared in the Control Hub, with no programmatic signal. They now reach `didFailWithError` (with the HTTP status + body).

### Changed

- **Delegate callbacks are guaranteed on the main thread.** `didFailWithError` and the other delegate callbacks always hop to the main queue before invoking the host, so host UI code never touches UIKit off-thread. Documented on the delegate protocol.
- **CI runs the test suite and fails on real build errors** (removed the `xcpretty || true` that masked failures).

### Documentation

- **README regenerated from the code.** Removed the stale "Technical Pending Issues" section (it denied app-closed detection, which the code does), fixed the Quick Start to `didFinishLaunching`, corrected the sync callbacks (`willStartSync` / `didCompleteSync`), documented the real `/ingest` payload and the two BGTask identifiers, and removed the ATT/IDFA block that implied a false privacy label. DocC trimmed to point at the README as the single source.

## [3.4.2] - 2026-06-27

### Changed

- **Alinhamento de versão com a suíte (3.4.2).** Sem mudança de comportamento no iOS — o ajuste desta versão (remoção de `USE_EXACT_ALARM`/`SCHEDULE_EXACT_ALARM`, watchdog com alarme inexato) é **Android-only**. O iOS agenda trabalho em background via `BGTaskScheduler`/region monitoring, não usa `AlarmManager`.

## [3.4.1] - 2026-06-27

### Fixed

- **Push token à prova de ordem (register-on-set).** `setPushToken`, quando o scan já está ativo e o token ainda não foi enviado (`PushTokenStore.tokenForPayload != nil`), força um register imediato (`registerDeviceIfNeeded(force:)` — o método passou a aceitar `force` para ignorar o TTL do `RegisterStore`) em vez de esperar o próximo sync; o register passou a chamar `PushTokenStore.markSent()` no sucesso. Assim o token chega ao backend independentemente de o app chamar `setPushToken` antes ou depois de `startScanning()` — antes, se o register-on-init já tivesse ocorrido, o device ficava sem push até o próximo register (TTL) ou até detectar um beacon.

## [3.4.0] - 2026-06-26

### Added

- **Device register on `startScanning()`.** The SDK now reports the device to the backend on init even before any beacon is detected, so the device is known from its first launch. Sends `POST /ingest` with `beacons: []` + `syncTrigger: "register"`, throttled by a 24h TTL + fingerprint (deviceId, appId, businessToken, sdkVersion, osVersion, appBuild) via a new `RegisterStore`. Reuses the existing device-payload builder; the normal beacon sync still skips empty payloads, so there are no spurious requests.

## [3.3.1] - 2026-06-11

### Fixed

- **BLE zone flap (phantom `bluetoothZoneExit`→`bluetoothZoneEnter`).** Cycles fired ~1ms apart, every 5-10 min, with the device stationary inside a beacon zone (13 occurrences confirmed in iPhone 16 Pro Max device logs over 2h). Root cause: `evaluateZonePresence` read `lastSeen` from `trackedBeacons`, but `cleanupExpiredBeacons` evicted entries after `beaconGracePeriod` (10s) — making the effective zone-exit grace 10s instead of the documented 60s. When the dict emptied, `evaluateZonePresence` hit `guard let last = lastBeaconSeen else { exit }` and fired exit immediately; the next BLE advert fired enter milliseconds later.
- Added cleanup-immune `lastBeaconSeenAt` as the source of truth for both `evaluateZonePresence` and `evaluateActiveGrace` (same trap, different consequence: spurious active→idle demotion). `trackedBeacons` cleanup no longer affects zone or active-mode lifecycles.
- **CoreLocation daemon churn → BLE delivery stalls.** Five call sites instantiated `CLLocationManager()` as a throwaway just to read `.accuracyAuthorization` / `.authorizationStatus`. Each transient instance triggered a TCC IPC (`tcc_send_request_authorization`), spun up a daemon-side client (`_CLClientCreateConnection`), and was dealloc'd ~2ms later. In device logs this manifested as init→dealloc cycles every ~1.5s with periodic `CLConnection::handleInterruption` events, correlating with ~11s gaps in background BLE ad delivery and the "entered zone but UI shows 0 beacons" symptom (zone entry driven by a single weak/far ad while close-by beacons hadn't been delivered yet). Replaced all five throwaways with a single, lifetime-scoped `static let authQueryManager = CLLocationManager()` (read-only — `startMonitoring` / `startUpdatingLocation` are NOT called on it). Added internal helper `sharedAccuracyAuthorization()` for `DeviceInfoCollector` telemetry.
- **Phantom ENTER after iOS termination + state restoration.** When iOS killed the app under memory/policy pressure while the device was inside a beacon zone, the subsequent CoreBluetooth State Restoration cold start would default `isInBluetoothZone = false`. The very first BLE advert delivered after the wake-up triggered the rising-edge branch in `trackBeacon` and fired `onBluetoothZoneEnter` + a "Entrou na zona" notification — even though the device never physically left. Confirmed in device logs: PID 395 (last activity 14:56) terminated by iOS, PID 400 cold-started 14:59:09.812 with `[BluetoothManager] State restoration triggered`, ENTER ZONE fired 15ms later at 14:59:09.827. Fix: persist `(isInBluetoothZone, lastBeaconSeenAt)` to UserDefaults on every state transition (rising/falling edges + `stopScanning`); restore at `BluetoothManager.init()` BEFORE any advert can be processed. Snapshots older than 1 hour are treated as stale and ignored — a genuinely new ENTER still fires.

### Changed

- `zoneExitGracePeriod` increased from **60s → 300s (5 min)** to absorb iOS background BLE delivery stalls observed after silent-push wake on iOS 26 (memory: `project_ios-wake-vector-forensics`). Trade-off: a real physical zone exit takes up to 5 min to fire on the BLE eye; the Location eye (region monitoring) still emits exit on its own channel sooner via GPS confirmation.

## [3.3.0] - 2026-06-10

### Added

- **`sdk.technology` in the `/ingest` payload.** New trailing `technology` parameter on `configure(businessToken:scanPrecision:maxQueuedPayloads:technology:)` (default `ios-native`). The value is persisted and restored on background relaunch, then shipped in the `sdk` block so the backend can attribute traffic per integration. The React Native / Flutter bridges pass `react-native` / `flutter`.
- **`EVENT-PARITY.md`.** Cross-SDK event & field parity matrix (iOS / Android / RN / Flutter) documenting common events and per-platform divergences.

### Changed

- **Wire version derives from the framework bundle — no version literal in Swift.** `BeAroundSDK.version` now reads `CFBundleShortVersionString` from the framework bundle (driven by the Xcode `MARKETING_VERSION`, kept in lockstep with the podspec and git tag by the release workflow) instead of returning a hardcoded string. The reported technology is now a single named constant (`BeAroundSDK.technology = "ios-native"`) referenced by `SDKInfo`, removing the duplicated `"ios-native"` literal.

### Fixed

- **Wire SDK version no longer stale.** The `/ingest` payload previously shipped a hardcoded `2.2.1` (the unused default in `SDKInfo`) regardless of the real SDK version. It now reports `BeAroundSDK.version` (3.3.0).

## [3.2.0] - 2026-06-07

### Changed

- **`setUserProperties` now merges** instead of replacing — a later partial update (adding `email`/`name`) no longer wipes a previously-set `internalId`. Call it right after `configure()` to attach the user's identity at startup.

### Added

- User identity (`internalId` and other user properties) is now **persisted** and restored when iOS relaunches the app in the background, so background events stay attributed to the user.

## [3.1.0] - 2026-06-07

### Added

- **Automatic push-token capture.** The SDK now swizzles `UIApplicationDelegate` push-token callbacks to capture APNs tokens without host integration.
- **APNs environment auto-detection.** Ingest payload now reports whether the build is `development` or `production` based on the embedded mobileprovision / entitlements.
- **Silent push auto-handling.** When silent pushes arrive, the SDK reacts without host glue and performs a deep-background sync.
- **SDK diagnostics snapshot.** `BeAroundSDK.shared.diagnostics()` returns a structured `BeAroundDiagnostics` snapshot (push token state, APNs env, last sync, eye status) for host-app observability.
- **Push-token TTL heartbeat.** The SDK periodically re-sends the push token to keep the server-side mapping fresh.
- **Apple Privacy Manifest (`PrivacyInfo.xcprivacy`).** Declares the SDK's data collection categories and required-reason APIs per Apple's 2024 requirement.
- **App state monitor.** New `AppStateMonitor` reports foreground/background transitions for more accurate session signals.
- **Offline batch storage.** Detections captured while offline are queued and flushed on the next successful connection.

### Changed

- **Background sync is now driven by BLE detection.** Deep-background uploads happen on beacon detection instead of relying solely on timers, improving freshness when the app is suspended.
- **Stable `deviceId` via Keychain.** `deviceId` is now stored in the Keychain (surviving reinstalls on the same device).
- **Single source of truth for the beacon UUID.** Internal callsites share `BeaconConstants.uuid` instead of duplicating the literal.

### Fixed

- Stale privacy note in the README (the SDK does not collect IDFA; it uses a Keychain-stored UUID).

### Docs

- DocC + README now document `diagnostics()`, `apnsEnvironment`, the TTL heartbeat, silent-push handling, and the Privacy Manifest.

---

## [3.0.0] - 2026-05-24

### Breaking changes

- **Removed GPS coordinate capture.** The SDK no longer collects latitude/longitude. Beacon presence detection (region monitoring + ranging) and the BLE eye remain fully functional — only the beacon-gated location window was removed.
- **Removed `BeAroundLocationCapture` public struct.**
- **Removed delegate methods** `didStartLocationCapture(reason:)` and `didCompleteLocationCapture(_:)`. Host apps that observed these must drop the implementations.
- **Internal `DeviceLocation` struct and `UserDevice.deviceLocation` field removed.** Ingest payload no longer carries a `deviceLocation` field.

### Added

- **`BeAroundSDK.requestLocationAuthorization(_:)`** — ergonomic API for opting into the Location eye (CLBeaconRegion monitoring) without importing CoreLocation directly. Accepts `.always` (recommended for force-quit survival) or `.whenInUse`.
- **`BeAroundLocationAuthorization`** public enum — the authorization level passed to `requestLocationAuthorization`.
- **Hybrid two-eye documentation.** README + DocC now explicitly state which wake-up path survives which kind of termination, including a force-quit decision table.
### Fixed

- **BLE scan stays ACTIVE across the SDK lifetime.** Previously `startScanning()` entered an IDLE duty cycle in foreground with the scanner OFF, and only registered the kernel BLE filter 5 minutes later via the first idle peek. A user who tapped Start and immediately swiped the app away never registered the filter and never got BT wake-up. The IDLE branch in `startScanning()` is removed; `sleepToIdle()` and `pauseScanning()` no longer call `stopScan()` (they were silently unregistering the kernel filter mid-session). The scan is now registered for the entire SDK process lifetime — exactly what CoreBluetooth state preservation & restoration requires.

### Empirical evidence

A live capture from `bluetoothd` on a real iPhone confirmed that after the user force-quits the app via swipe-up, iOS removes the SDK's BLE scan filter from the kernel — `won't resurrect. Reason: killed by user`. The documentation now states this as fact (replacing the previous, incorrect note that Path A "historically survives force-quit better than Path B"). The Location eye is the only path that survives a user force-quit on iOS.

### Migration

- If you implemented `didStartLocationCapture` / `didCompleteLocationCapture`, delete those methods (or leave them — they are no-ops).
- If you read `UserDevice.deviceLocation` server-side, the field is gone from the ingest payload.
- If your app needs force-quit-survival: call `BeAroundSDK.shared.requestLocationAuthorization(.always)` during onboarding (or wherever you currently prompt for permissions), and ensure `NSLocationAlwaysAndWhenInUseUsageDescription` + `NSLocationWhenInUseUsageDescription` are present in Info.plist.

---

## [2.4.0] - 2026-05-21

### Changed

- **Location is now strictly beacon-gated.** GPS (`startUpdatingLocation`) and iBeacon ranging (`startRangingBeacons`) only run while iOS reports the device is inside the beacon region. Outside the region, only kernel-level region monitoring stays on — effectively zero battery cost.
- **BLE central scan is gated by region presence.** `CBCentralManager.scanForPeripherals` no longer runs continuously on SDK start; it activates on region entry and stops on region exit.
- **Removed continuous `significantLocationChanges` monitoring.** The SDK no longer tracks coarse cell-tower-based location movements in background. Wake-up for terminated apps now relies on BLE region monitoring + `BackgroundTaskManager` only.
- **Capture-window GPS model.** When a beacon is detected, the SDK opens a one-shot GPS capture window (30s in foreground, 15s in background). The window closes on first fix with `horizontalAccuracy ≤ 30m` or on timeout. While beacons remain in range and the cached fix is fresh (<10min), GPS stays off.

### Added

- `BeAroundSDKDelegate.didEnterBeaconRegion()` — fires when iOS reports BLE region entry.
- `BeAroundSDKDelegate.didExitBeaconRegion()` — fires on region exit.
- `BeAroundSDKDelegate.didStartLocationCapture(reason:)` — fires when a beacon-triggered GPS capture window opens.
- `BeAroundSDKDelegate.didCompleteLocationCapture(_ result: BeAroundLocationCapture)` — fires when the window closes, with the acquired coordinate (if any) and the closing outcome.
- `BeAroundSDKDelegate.didChangeActiveScanState(isActive:)` — fires when ranging+BLE active scanning toggles (true on region entry, false on exit).
- `BeAroundLocationCapture` public struct describing the outcome of a capture window (reason, location?, outcome, timestamp, hasFix).
- All new delegate methods ship with default no-op implementations — no breaking change for existing integrators.

### Fixed

- Duty-cycle timer no longer resumes ranging outside the beacon region. Previously, `BearoundSDK.startSyncTimer` would call `beaconManager.resumeRanging()` on every cycle without a region check, leaving CoreLocation active (and the iOS location indicator visible) even when no beacon was nearby.
- `BluetoothManager.stopScanning()` now also clears `pendingAutoStart`, preventing a deferred Bluetooth power-on from sneaking a scan back in after region exit.

### Battery impact

For an app that spends most of its time outside any beacon region, this release drops CoreLocation + BLE active duty cycle to ~0 outside the region. Expect noticeable battery savings on users who carry the app but rarely encounter beacons.

---

## [2.3.7] - 2026-02-26

### Added

- **Scan Precision Mode**: Replaced `ForegroundScanInterval` and `BackgroundScanInterval` with a single `ScanPrecision` enum (`.high`, `.medium`, `.low`) that controls duty cycle for both BLE and CoreLocation scanning.
  - **High**: Continuous BLE + CL scanning, sync every 15s
  - **Medium**: 3 cycles of 10s scan / 10s pause per 60s interval
  - **Low**: 1 cycle of 10s scan / 50s pause per 60s interval
- **Independent BLE + CL scanning**: BLE and CoreLocation now start independently based on their own authorization status, instead of mutually exclusive modes.
- **Precise Location detection**: SDK now detects when iOS "Precise Location" is disabled (reduced accuracy) and disables CoreLocation beacon ranging, falling back to BLE-only.
- **Chunked retry queue drain**: Offline retry batches are now sent in chunks of 5 batches per API call, chaining sequentially until the queue is fully drained. Previously sent one batch per sync cycle.
- **os_log diagnostics**: Added structured `os_log` logging for BLE/CL scanning state changes.
- **`bleDiagnosticInfo` property**: Public diagnostic string for debugging BLE/CL scanning issues.
- **Detection Log tab**: New tab in the demo app (BeAroundScan) for viewing beacon detection history.
- **Duty Cycle Control**: BLE `pauseScanning()`/`resumeScanning()` and CL ranging pause/resume synchronized per precision mode.
- **Immediate Ranging on Region Entry**: When entering a beacon region during a duty cycle pause in foreground, ranging starts immediately.
- **Android Migration Guide**: Added `ANDROID.md` with full implementation guide for Android SDK.

### Changed

- **`configure()` API simplified**: Replaced `foregroundScanInterval` + `backgroundScanInterval` parameters with single `scanPrecision` parameter.
- **Battery Optimization**: GPS (`startUpdatingLocation`) now only runs in foreground to reduce background battery consumption.
- **`isScanning`**: Now returns `true` if either BLE or CL is scanning (was exclusive).
- **`stopScanning()`**: Stops both BLE and CL independently.
- **BLE beacon cleanup**: Only removes BLE-only beacons that left range; CL-detected beacons are preserved.
- **BLE beacon merge**: When CL is already tracking a beacon, BLE updates no longer overwrite CL data (CL has better proximity/accuracy).
- **Removed `isBluetoothOnlyMode`**: No longer needed; BLE and CL operate independently.
- **Removed `ForegroundScanInterval` and `BackgroundScanInterval` enums**: Replaced by `ScanPrecision`.
- **Removed `currentSyncInterval` and `currentScanDuration` public properties**: Replaced by `currentScanPrecision`.

### Breaking Changes

- `configure(businessToken:foregroundScanInterval:backgroundScanInterval:maxQueuedPayloads:)` replaced by `configure(businessToken:scanPrecision:maxQueuedPayloads:)`.
- `ForegroundScanInterval` and `BackgroundScanInterval` enums removed. Use `ScanPrecision` instead.
- `currentSyncInterval` and `currentScanDuration` properties removed. Use `currentScanPrecision` instead.

---

## [2.3.6] - 2026-02-20

### Added

- **Bluetooth-Only Fallback Scanning**: When Location permission is not authorized, the SDK now automatically falls back to Bluetooth-only mode using CoreBluetooth, allowing beacon detection without Location Services.
- **`BeaconProximity` enum**: Replaces `CLProximity` with a custom enum that includes `.bt` case for beacons detected via Bluetooth-only mode.
- **`BeaconDiscoverySource` enum**: Tracks how each beacon was discovered (`.coreLocation`, `.serviceUUID`, `.name`).
- **`discoverySources` property on `Beacon`**: Set indicating which discovery methods detected the beacon.
- **Sync lifecycle delegate methods**: `willStartSync(beaconCount:)` and `didCompleteSync(beaconCount:success:error:)` for monitoring sync operations.
- **Background beacon detection delegate**: `didDetectBeaconInBackground(beacons:)` now provides the full array of detected beacons instead of just a count.
- **BLE scan refresh on unlock**: Automatically refreshes BLE scanning when the device is unlocked to capture fresh Service Data.
- **Background BLE scanning with state restoration**: CoreBluetooth state restoration support for background wake-ups.
- **Device identifier caching**: Persistent device identifier with cache support.
- **Background task processing**: Added `scheduleProcessingTask()` for BGTaskScheduler.

### Changed

- **`Beacon.proximity`** type changed from `CLProximity` to `BeaconProximity`.
- **`didDetectBeaconInBackground`** delegate signature changed from `beaconCount: Int` to `beacons: [Beacon]`.
- **`startScanning()`** now checks Location authorization and automatically selects between Location+Bluetooth or Bluetooth-only mode.
- **Auto-configuration from storage** now supports both Location and Bluetooth-only relaunch paths.
- BLE beacons are merged with CoreLocation beacons before sync, enriching data with metadata from both sources.

### Breaking Changes

- `Beacon.proximity` is now `BeaconProximity` instead of `CLProximity`.
- `didDetectBeaconInBackground(beaconCount:)` replaced by `didDetectBeaconInBackground(beacons:)`.

---

## [2.2.2] - 2026-01-22

### Changed

- **5s Interval Continuous Mode**: When `foregroundScanInterval` is set to `.seconds5`, the SDK now operates in continuous mode (scanDuration = 5s, pauseDuration = 0s) for real-time beacon detection without pauses.
- **Beacon Persistence**: Collected beacons are no longer cleared after sync. This allows continuous tracking of beacon presence and prevents gaps in detection during rapid scans.

### Technical Details

- Modified `SDKConfiguration.scanDuration(for:)` to return full interval when interval == 5s
- Removed `collectedBeacons.removeAll()` from sync operations to maintain beacon state

---

## [2.2.1] - 2026-01-20

### 🔧 Code Quality Improvements

This patch release fixes compiler warnings and improves code quality.

### 🐛 Fixed

- **APIClient.swift**: Changed `var` to `let` for immutable variables (`hardware`, `screen`, `memory`, `appState`)
- **DeviceInfoCollector.swift**: Fixed `NSLock` usage in async contexts (Swift 6 compatibility)
- **DeviceInfoCollector.swift**: Updated deprecated `subscriberCellularProvider` API

### 📚 Documentation

- Updated README.md to reflect v2.2.0 changes
- Fixed BackgroundScanInterval enum documentation (added `.seconds15`, `.seconds30`, `.seconds45`)
- Removed references to deprecated `enableBluetoothScanning` and `enablePeriodicScanning` parameters
- Updated SDK version references from 2.1.0 to 2.2.0 in examples

---

## [2.2.0] - 2026-01-17

### 🚀 Major Background Improvements

This release adds comprehensive background execution support with multiple fallback mechanisms to ensure beacon data is synced even when the app is completely closed.

### ⚠️ Breaking Changes

- **Removed `enableBluetoothScanning` parameter**: Bluetooth scanning is now always enabled when available
- **Removed `enablePeriodicScanning` parameter**: Periodic scanning behavior is now automatic based on app state

**Before (v2.1.x):**
```swift
BeAroundSDK.shared.configure(
    businessToken: "token",
    foregroundScanInterval: .seconds30,
    backgroundScanInterval: .seconds90,
    maxQueuedPayloads: .large,
    enableBluetoothScanning: true,    // ❌ REMOVED
    enablePeriodicScanning: true      // ❌ REMOVED
)
```

**After (v2.2.0):**
```swift
BeAroundSDK.shared.configure(
    businessToken: "token",
    foregroundScanInterval: .seconds30,
    backgroundScanInterval: .seconds90,
    maxQueuedPayloads: .large
)
```

### ✨ Added

#### BGTaskScheduler Support (iOS 13+)
- **New `BackgroundTaskManager` class**: Manages `BGTaskScheduler` for scheduled background syncs
  - `registerTasks()`: Register background task identifiers (call in AppDelegate)
  - `scheduleSync()`: Schedule sync for ~15 minutes later
  - `cancelPendingTasks()`: Cancel pending background tasks
- Task identifier: `io.bearound.sdk.sync`

#### Significant Location Changes
- SDK now monitors significant location changes (~500m movement)
- When user moves significantly, SDK wakes up and syncs pending beacons
- New `onSignificantLocationChange` callback in `BeaconManager`
- Automatic start/stop with `startScanning()`/`stopScanning()`

#### Background Fetch Support
- New public `performBackgroundFetch(completion:)` method
- Call from `application(_:performFetchWithCompletionHandler:)` in AppDelegate
- Auto-configures SDK from saved settings if needed

#### Scanning State Persistence
- `isScanning` state now persisted to `UserDefaults`
- SDK respects user intention on background relaunch
- If user had stopped scanning, SDK won't auto-restart

### 🐛 Fixed

1. **Empty beacons sync logging**: Added `NSLog` when `syncBeacons()` is called with no beacons collected
2. **Background logging visibility**: Replaced all `print()` with `NSLog()` in `SDKConfigStorage` (print doesn't work in background)
3. **Unused variable cleanup**: Removed unused `isTemporaryRanging` variable
4. **Duplicate Region Monitoring**: Added guard in `startMonitoring()` to prevent duplicate region setup
5. **Duplicate `didEnterRegion` calls**: Added `isProcessingRegionEntry` flag to prevent double processing

### Changed

- `startScanning()` now:
  - Persists scanning state to storage
  - Schedules BGTaskScheduler sync
  - Starts significant location monitoring
- `stopScanning()` now:
  - Persists scanning state to storage
  - Cancels pending background tasks
  - Stops significant location monitoring
- `autoConfigureFromStorage()` now respects `isScanning` state

### 📚 Documentation

- Added comprehensive background integration guide to README
- Added BGTaskScheduler setup instructions
- Added Background Fetch integration example
- Added background execution mechanism comparison table

### Technical Details

#### Background Execution Architecture

```
┌────────────────────────────────────────────────────────────┐
│                  Background Triggers                        │
├─────────────┬─────────────┬─────────────┬─────────────────┤
│   Region    │ Significant │  Background │ BGTaskScheduler │
│  Monitoring │  Location   │    Fetch    │                 │
└──────┬──────┴──────┬──────┴──────┬──────┴────────┬────────┘
       │             │             │               │
       ▼             ▼             ▼               ▼
┌────────────────────────────────────────────────────────────┐
│                     BeAroundSDK                            │
│  autoConfigureFromStorage() → performBackgroundFetch() →   │
│               syncBeacons()                                │
└────────────────────────────────────────────────────────────┘
```

#### Info.plist Requirements

```xml
<key>UIBackgroundModes</key>
<array>
   <string>location</string>
   <string>fetch</string>
   <string>processing</string>
   <string>bluetooth-central</string>
</array>

<key>BGTaskSchedulerPermittedIdentifiers</key>
<array>
   <string>io.bearound.sdk.sync</string>
</array>
```

#### AppDelegate Integration

```swift
func application(_ application: UIApplication, didFinishLaunchingWithOptions...) -> Bool {
    if #available(iOS 13.0, *) {
        BackgroundTaskManager.shared.registerTasks()
    }
    application.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalMinimum)
    return true
}

func application(_ application: UIApplication, performFetchWithCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
    BeAroundSDK.shared.performBackgroundFetch { success in
        completionHandler(success ? .newData : .noData)
    }
}
```

### Requirements

- iOS 13.0+
- `location` in UIBackgroundModes
- `fetch` in UIBackgroundModes
- `processing` in UIBackgroundModes
- "Always" location permission recommended

---

## [2.1.1] - 2026-01-17

### 🐛 Fixed - Background Execution (Critical)

This release fixes critical issues preventing the SDK from working when the app is completely closed (terminated).

#### Problems Fixed

1. **Configuration Persistence**: Added `SDKConfigStorage` to persist SDK configuration
   - When iOS relaunches the app via Region Monitoring, the SDK now auto-configures from saved settings
   - Configuration is saved to `UserDefaults` when `configure()` is called
   - SDK automatically loads configuration on init when launched in background

2. **Background Ranging Timeout**: Reduced background ranging timer from 30s to 10s
   - iOS only allows ~30 seconds of background execution
   - Previous 30-second ranging caused background task expiration before sync
   - Now ranging completes well within iOS time limits

3. **Beacon Region Storage**: Fixed `beaconRegion` being nil when app is relaunched
   - Region is now stored from `didEnterRegion` callback
   - `onBackgroundRangingComplete` callback now works correctly

4. **Immediate Background Sync**: Added immediate sync when first beacon is detected in background
   - New `onFirstBackgroundBeaconDetected` callback triggers sync immediately
   - Ensures beacons are sent before iOS terminates the app
   - Final sync still occurs when ranging completes

### ✨ Added

- `SDKConfigStorage` class for persistent configuration storage
- Auto-configuration on background relaunch
- `onFirstBackgroundBeaconDetected` callback for immediate sync
- `CaseIterable` conformance to all scan interval enums

### Changed

- `ForegroundScanInterval`, `BackgroundScanInterval`, and `MaxQueuedPayloads` enums now use `rawValue`
- Background ranging timer reduced from 30s to 10s
- SDK now marks `isScanning = true` when relaunched by beacon monitoring

### Technical Details

#### Background Execution Flow (Fixed)

```
1. App terminated by user (swipe up)
2. User enters beacon region
3. iOS relaunches app via Region Monitoring
4. SDK auto-configures from UserDefaults ← NEW
5. didEnterRegion triggers 10-second ranging ← REDUCED from 30s
6. First beacon detected → immediate sync ← NEW
7. 10 seconds later → final sync
8. Background task ends properly ← FIXED
9. iOS suspends app (not terminated)
```

#### Configuration Persistence

```swift
// Configuration is automatically saved when you call configure()
BeAroundSDK.shared.configure(businessToken: "your-token")

// When app is relaunched in background, SDK loads saved config
// No code changes required - it's automatic!
```

### Requirements

- iOS 13.0+
- `location` in UIBackgroundModes
- `fetch` in UIBackgroundModes (recommended for background refresh)
- "Always" location permission for best results

---

## [2.1.0] - 2026-01-12

### ✨ Added

- **Configurable Scan Intervals**: New enums for fine-grained control over scan behavior
  - `ForegroundScanInterval`: Configure foreground scan intervals from 5 to 60 seconds (in 5-second increments)
  - `BackgroundScanInterval`: Configure background scan intervals (60s, 90s, or 120s)
  - Default: 15 seconds for foreground, 60 seconds for background

- **Configurable Retry Queue**: New `MaxQueuedPayloads` enum to control retry queue size
  - `.small` (50 failed batches)
  - `.medium` (100 failed batches) - default
  - `.large` (200 failed batches)
  - `.xlarge` (500 failed batches)
  - Replaces fixed limit of 10 batches with configurable options
  - Each batch can contain multiple beacons from a single sync

### Changed

- **Configuration API**: `configure()` method now accepts enum parameters instead of raw `TimeInterval`
  - `foregroundScanInterval: ForegroundScanInterval = .seconds15`
  - `backgroundScanInterval: BackgroundScanInterval = .seconds60`
  - `maxQueuedPayloads: MaxQueuedPayloads = .medium`
  - Old `syncInterval` parameter removed in favor of separate foreground/background intervals

- **Dynamic Interval Switching**: SDK now automatically switches between foreground and background intervals based on app state
- **Improved Resilience**: Increased default retry queue from 10 to 100 failed batches

### Migration

**Before (v2.0.1):**
```swift
BeAroundSDK.shared.configure(
    businessToken: "your-token",
    syncInterval: 15
)
```

**After (v2.1.0):**
```swift
// Using defaults (recommended)
BeAroundSDK.shared.configure(businessToken: "your-token")

// Custom configuration
BeAroundSDK.shared.configure(
    businessToken: "your-token",
    foregroundScanInterval: .seconds30,
    backgroundScanInterval: .seconds90,
    maxQueuedPayloads: .large
)
```

### Technical Details

- Scan duration formula unchanged: `scanDuration = max(5, min(syncInterval / 3, 10))`
- Backoff retry logic unchanged: exponential backoff with max 60s delay
- All existing scanning and sync behaviors preserved

---

## [2.0.1] - 2026-01-07

### ⚠️ Breaking Changes

**Authentication Update**: SDK now requires business token instead of appId for authentication.

### Changed

- **Configuration**: `configure()` now requires `businessToken` parameter (replaces `appId`)
- **Auto-detection**: `appId` automatically extracted from `Bundle.main.bundleIdentifier`
- **Authorization**: Business token sent in `Authorization` header for all API requests

### Fixed

- BeaconManager stability improvements (guards to prevent operations after scanning stopped)
- Memory cleanup in `stopScanning()` method
- Race conditions in ranging operations

### Migration

**Before (v2.0.0):**
```swift
BeAroundSDK.shared.configure(appId: "com.example.app", syncInterval: 10)
```

**After (v2.0.1):**
```swift
BeAroundSDK.shared.configure(businessToken: "your-token-here", syncInterval: 10)
```

---

## [2.0.0] - 2025-12-29

### 🔥 BREAKING CHANGES - Complete SDK Rewrite

This is a **major rewrite** of the SDK with a completely new architecture. The entire codebase was refactored from scratch.

### ⚠️ Migration Required

**This version is NOT backward compatible with v1.x.** You will need to update your integration code.

### What Changed

#### Architecture
- **Complete rewrite** of the SDK core
- New modular architecture with clear separation of concerns
- Improved background processing with proper app state management
- Better memory management and lifecycle handling

#### New API

**Old API (v1.x - REMOVED):**
```swift
let bearound = Bearound(clientToken: token, isDebugEnable: true)
bearound.startServices()
bearound.addBeaconListener(listener)
```

**New API (v2.0):**
```swift
let sdk = BeAroundSDK.shared
sdk.configure(appId: appId, syncInterval: 10)
sdk.delegate = self
sdk.startScanning()
```

#### Key Changes

1. **Singleton Pattern**: Now uses `BeAroundSDK.shared` instead of creating instances
2. **Delegate-Based**: Replaced listener pattern with protocol-based delegates
3. **Simplified Configuration**: One-time configuration with `configure()`
4. **Better Sync Control**: Configurable sync intervals with periodic/continuous modes
5. **Enhanced Metadata**: Optional Bluetooth scanning for beacon metadata (firmware, battery, etc.)
6. **User Properties**: Support for custom user properties attached to beacon data

### Added

- `BeAroundSDK` class with singleton pattern
- `BeAroundSDKDelegate` protocol for event callbacks:
  - `didUpdateBeacons(_:)` - Beacon detection updates
  - `didFailWithError(_:)` - Error handling
  - `didChangeScanning(isScanning:)` - Scanning state changes
  - `didUpdateSyncStatus(secondsUntilNextSync:isRanging:)` - Sync countdown
- `UserProperties` model for custom user data
- `BeaconMetadata` for enhanced beacon information via Bluetooth
- Periodic scanning mode with configurable scan/pause durations
- Background ranging support with proper state management
- Circuit breaker pattern for API failure handling (10 consecutive failures)
- Retry queue for failed beacon batches (up to 10 batches)
- Exponential backoff for retry logic (5s, 10s, 20s, 40s, max 60s)

### Changed

- **Module name**: Still `BearoundSDK` but class is now `BeAroundSDK`
- **Configuration**: Now uses `configure(appId:syncInterval:enableBluetoothScanning:enablePeriodicScanning:)`
- **Scanning control**: `startScanning()` / `stopScanning()` instead of `startServices()` / `stopServices()`
- **Event handling**: Delegate pattern instead of listener pattern
- **Background mode**: Automatic switching between periodic and continuous modes
- **API payload structure**: More comprehensive device and SDK information
- **Logs**: All logs now use `[BeAroundSDK]` tag (was inconsistent before)

### Removed

- `Bearound` class (replaced by `BeAroundSDK`)
- Listener pattern (`BeaconListener`, `SyncListener`, `RegionListener`)
- `clientToken` configuration (now uses `appId`)
- `isDebugEnable` parameter (logging is always enabled)
- Old API methods: `addBeaconListener()`, `removeBeaconListener()`, etc.
- Event type tracking (`enter`, `exit`, `lost`)

### Features

#### Periodic Scanning
```swift
sdk.configure(
    appId: "com.example.app",
    syncInterval: 30,  // Sync every 30 seconds
    enablePeriodicScanning: true  // Save battery
)
```

#### Bluetooth Metadata Scanning
```swift
sdk.configure(
    appId: "com.example.app",
    syncInterval: 10,
    enableBluetoothScanning: true  // Get battery, firmware, etc.
)
```

#### User Properties
```swift
let properties = UserProperties(
    internalId: "user123",
    email: "user@example.com",
    name: "John Doe",
    customProperties: ["tier": "premium"]
)
sdk.setUserProperties(properties)
```

#### Delegate Implementation
```swift
class MyViewController: UIViewController, BeAroundSDKDelegate {
    func didUpdateBeacons(_ beacons: [Beacon]) {
        print("Found \(beacons.count) beacons")
    }
    
    func didFailWithError(_ error: Error) {
        print("Error: \(error.localizedDescription)")
    }
    
    func didChangeScanning(isScanning: Bool) {
        print("Scanning: \(isScanning)")
    }
    
    func didUpdateSyncStatus(secondsUntilNextSync: Int, isRanging: Bool) {
        print("Next sync in: \(secondsUntilNextSync)s, Ranging: \(isRanging)")
    }
}
```

### Fixed

- Module/class name conflict that prevented framework builds
- Background state detection issues
- Memory leaks in timer management
- Inconsistent logging tags
- Thread safety issues in beacon collection
- Background task lifecycle management

### Technical Details

#### New Models

- `Beacon`: UUID, major, minor, RSSI, proximity, accuracy, timestamp, metadata, txPower
- `BeaconMetadata`: Firmware version, battery level, movements, temperature, txPower, RSSI from BLE, connectivity
- `SDKConfiguration`: App ID, sync interval, Bluetooth scanning, periodic scanning, scan duration
- `SDKInfo`: App ID, SDK version, platform, build number
- `UserDevice`: Comprehensive device information (manufacturer, model, OS, battery, network, permissions, etc.)
- `UserProperties`: Internal ID, email, name, custom properties dictionary

#### New Managers

- `BeaconManager`: CoreLocation-based beacon ranging
- `BluetoothManager`: CoreBluetooth-based metadata scanning
- `DeviceInfoCollector`: Device telemetry collection
- `APIClient`: Network communication with retry logic

### Migration Guide

#### Step 1: Update Initialization

**Before (v1.x):**
```swift
let bearound = Bearound(clientToken: "your-token", isDebugEnable: true)
bearound.startServices()
```

**After (v2.0):**
```swift
let sdk = BeAroundSDK.shared
sdk.configure(appId: "com.example.app", syncInterval: 10)
sdk.delegate = self  // Conform to BeAroundSDKDelegate
sdk.startScanning()
```

#### Step 2: Replace Listeners with Delegate

**Before (v1.x):**
```swift
class MyBeaconListener: BeaconListener {
    func onBeaconsDetected(_ beacons: [Beacon], eventType: String) {
        // Handle beacons
    }
}
bearound.addBeaconListener(MyBeaconListener())
```

**After (v2.0):**
```swift
class MyViewController: UIViewController, BeAroundSDKDelegate {
    func didUpdateBeacons(_ beacons: [Beacon]) {
        // Handle beacons
    }
}
```

#### Step 3: Update Beacon Access

**Before (v1.x):**
```swift
let activeBeacons = bearound.getActiveBeacons()
let allBeacons = bearound.getAllBeacons()
```

**After (v2.0):**
```swift
// Beacons are now delivered via delegate callbacks
func didUpdateBeacons(_ beacons: [Beacon]) {
    self.beacons = beacons
}
```

### Requirements

- iOS 13.0+
- Swift 5.0+
- Xcode 11.0+

### Dependencies

- CoreLocation
- CoreBluetooth
- Foundation
- UIKit

---

## [1.2.1] - 2025-12-10

### Added
- `clientToken` field now included in `IngestPayload` for proper authentication
- Beacon-specific telemetry data in `BeaconPayload`:
  - `rssi`: Signal strength for each beacon
  - `approxDistanceMeters`: Distance estimation per beacon
  - `txPower`: Transmission power per beacon
- `Sendable` conformance to `Beacon` struct for Swift concurrency safety

### Changed
- **IngestPayload structure improvement**:
  - Moved `clientToken` from scan context to root level of payload
  - Moved beacon-specific metrics (`rssi`, `approxDistanceMeters`, `txPower`) from `ScanContext` to individual `BeaconPayload` items
  - `ScanContext` now contains only session-level data (`scanSessionId`, `detectedAt`)
- **Swift concurrency improvements**:
  - `BeaconActionsDelegate` protocol marked with `@MainActor` for thread safety
  - `Bearound` class marked with `@MainActor`
  - `BeaconScanner` and `BeaconTracker` now dispatch delegate calls to main actor using `Task { @MainActor in }`
  - Removed unnecessary `DispatchQueue.main.async` calls, relying on `@MainActor` isolation
- **DeviceInfoService**:
  - `createScanContext()` simplified - no longer requires beacon-specific parameters
- **Version bump**: Updated to 1.2.1 in `BeAroundSDKConfig.version`

### Fixed
- Thread safety issues with beacon delegate calls now properly isolated to main actor
- Concurrency warnings when updating beacon lists from background threads
- Data structure inconsistency where beacon metrics were shared across all beacons instead of per-beacon

### Technical Details

#### New Payload Structure (v1.2.1):
```json
{
  "clientToken": "your-client-token-here",
  "beacons": [
    {
      "uuid": "E25B8D3C-947A-452F-A13F-589CB706D2E5",
      "name": "B:1.0_1000.2000_100_0_20",
      "rssi": -63,
      "approxDistanceMeters": 1.8,
      "txPower": -59
    },
    {
      "uuid": "E25B8D3C-947A-452F-A13F-589CB706D2E5",
      "name": "B:1.0_2000.3000_95_0_22",
      "rssi": -78,
      "approxDistanceMeters": 5.2,
      "txPower": -59
    }
  ],
  "sdk": { ... },
  "userDevice": { ... },
  "scanContext": {
    "scanSessionId": "scan_98DF10",
    "detectedAt": 1735940400000
  }
}
```

**Key improvements over 1.2.0:**
- Each beacon now has its own signal strength and distance data
- Authentication token moved to root level for better API design
- Session context simplified to only session-level data

### Migration from 1.2.0

No breaking changes for public API consumers. The changes are internal to payload structure and concurrency handling. If you're upgrading from 1.2.0, no code changes are required.

## [1.2.0] - 2025-12-08

### Added
- **DeviceInfoService**: new singleton service for comprehensive device information collection
  - SDK information (version, platform, app ID, build)
  - Full user device information:
    - Manufacturer, model, OS, OS version
    - Timestamp, timezone
    - Battery level, charging status
    - Low Power Mode
    - Bluetooth state
    - Location permission and accuracy
    - Notification permission
    - Network type (Wi-Fi, cellular, Ethernet)
    - Cellular generation (2G, 3G, 4G, 5G)
    - Roaming status
    - RAM information
    - Screen resolution
    - Advertising ID (IDFA) and tracking status
    - App state (foreground/background)
    - App uptime
    - Cold-start detection
  - Scan context:
    - RSSI (signal strength)
    - TX Power
    - Approximate distance in meters
    - Scan-session ID
    - Detection timestamp

- **IngestPayload**: new structured data model for the ingest endpoint
  - `BeaconPayload`: represents a single beacon
  - `SDKInfo`: SDK information
  - `UserDeviceInfo`: full device information
  - `ScanContext`: beacon scan context

- **New public methods on BearoundSDK**:
  - `createIngestPayload(for:sdkVersion:)`: builds a complete ingest payload
  - `sendBeaconsWithFullInfo(_:completion:)`: sends beacons with full telemetry

- **BeAroundSDKConfig**: new centralized struct for SDK configuration
  - `version`: SDK version (single source of truth)
  - `name`: SDK name (`"BeAroundSDK"`)
  - `logTag`: tag used across all logs (`"[BeAroundSDK]"`)

### Changed
- **APIService**:
  - Removed the legacy `PostData` type (no longer compatible with older versions)
  - Removed the legacy `sendBeacons(_:completion:)` method
  - Only `sendIngestPayload(_:completion:)` remains, for the new format

- **BearoundSDK**:
  - Internal `sendBeacons(type:_:)` now uses the new `IngestPayload` format
  - Every API call now includes full device telemetry
  - `createIngestPayload()` now defaults to `BeAroundSDKConfig.version`
  - Initialization log in `startServices()` updated to use the centralized version

- **Constants.swift**:
  - Restructured to centralize SDK configuration
  - Introduced `BeAroundSDKConfig` as the public struct for global settings
  - `Constants` is now `internal` and reads from `BeAroundSDKConfig`

- **DeviceInfoService**:
  - `getSDKInfo()` now defaults to `BeAroundSDKConfig.version`

### Removed
- `PostData` struct (legacy format, discontinued)
- `APIService.sendBeacons(_:completion:)` method

### Deprecated
- `SDK.version` (use `BeAroundSDKConfig.version` instead)
- `DesignSystemVersion.current` (use `BeAroundSDKConfig.version` instead)

### Migration Guide

If you were using the legacy API, update your code as follows:

#### Before (legacy format — no longer supported):
```swift
// This code no longer works
let postData = PostData(
    deviceType: "iOS",
    clientToken: token,
    sdkVersion: "1.1.0",
    idfa: idfa,
    eventType: "enter",
    appState: "foreground",
    beacons: beacons
)
```

#### After (new format):
```swift
// Option 1: use the convenience method (recommended)
await sdk.sendBeaconsWithFullInfo(beacons) { result in
    switch result {
    case .success(let data):
        print("Beacons sent successfully")
    case .failure(let error):
        print("Error: \(error)")
    }
}

// Option 2: build the payload manually
let payload = await sdk.createIngestPayload(for: beacons)
// Use the payload as needed
```

### Technical Details

#### DeviceInfoService — new capabilities:
```swift
// Singleton for global access
let service = DeviceInfoService.shared

// Get SDK info (defaults to BeAroundSDKConfig.version)
let sdkInfo = service.getSDKInfo()

// Or pass a custom version when needed
let customSdkInfo = service.getSDKInfo(version: "1.2.0")

// Get device info (async)
let deviceInfo = await service.getUserDeviceInfo()

// Build a scan context
let scanContext = service.createScanContext(
    rssi: -63,
    txPower: -59,
    approxDistanceMeters: 1.8
)

// Generate a new scan-session ID
service.generateNewScanSession()

// Mark the end of cold start
service.markWarmStart()
```

#### BeAroundSDKConfig — centralized version:
```swift
// ✅ CORRECT: use BeAroundSDKConfig
let version = BeAroundSDKConfig.version // "1.2.0"
let sdkName = BeAroundSDKConfig.name    // "BeAroundSDK"
let logTag = BeAroundSDKConfig.logTag   // "[BeAroundSDK]"

// ❌ DEPRECATED: do not use
let oldVersion1 = SDK.version              // Deprecated
let oldVersion2 = DesignSystemVersion.current // Deprecated
```

#### Formato do Payload JSON:
O novo formato enviado ao endpoint `/ingest`:

```json
{
  "beacons": [
    {
      "uuid": "E25B8D3C-947A-452F-A13F-589CB706D2E5",
      "name": "B:1.0_1000.2000_100_0_20"
    }
  ],
  "sdk": {
    "version": "1.2.0",
    "platform": "ios",
    "appId": "com.example.app",
    "build": 210
  },
  "userDevice": {
    "manufacturer": "Apple",
    "model": "iPhone 13",
    "os": "ios",
    "osVersion": "17.2",
    "timestamp": 1735940400000,
    "timezone": "America/Sao_Paulo",
    "batteryLevel": 0.78,
    "isCharging": false,
    "lowPowerMode": false,
    "bluetoothState": "on",
    "locationPermission": "authorized_when_in_use",
    "locationAccuracy": "full",
    "notificationsPermission": "authorized",
    "networkType": "wifi",
    "cellularGeneration": "4g",
    "ramTotalMb": 4096,
    "ramAvailableMb": 1280,
    "screenWidth": 1170,
    "screenHeight": 2532,
    "advertisingId": "...",
    "adTrackingEnabled": true,
    "appInForeground": true,
    "appUptimeMs": 12345,
    "coldStart": false
  },
  "scanContext": {
    "rssi": -63,
    "txPower": -59,
    "approxDistanceMeters": 1.8,
    "scanSessionId": "scan_98DF10",
    "detectedAt": 1735940400000
  }
}
```

### Breaking Changes
**Heads-up**: this release contains breaking changes.

1. The `PostData` struct was removed
2. `APIService.sendBeacons(_:completion:)` was removed
3. The legacy payload format is no longer supported

If you are migrating from a prior version, you **must** update your code to use the new `IngestPayload` format.

### Improvements
Architecture improvements:

1. **Centralized version**: the SDK version now lives in a single location (`BeAroundSDKConfig.version`)
2. **Cleaner code**: eliminated duplicated version strings
3. **Better maintainability**: to bump the version, change a single value in `Constants.swift`
4. **Deprecated APIs flagged**: legacy structs (`SDK`, `DesignSystemVersion`) now emit compiler warnings

### How to Update SDK Version
To bump the SDK version in the future:

1. Open `Constants.swift`
2. Find `BeAroundSDKConfig.version`
3. Update the value: `public static let version: String = "X.Y.Z"`
4. Update this CHANGELOG.md
5. Commit and tag: `git tag vX.Y.Z`

**Important**: never change the version in any other file. Everything must read from `BeAroundSDKConfig.version`.

### Requirements
- iOS 13.0+
- Swift 5.0+
- Xcode 11.0+

### Dependencies
- CoreLocation
- CoreBluetooth
- AdSupport
- AppTrackingTransparency
- Network
- CoreTelephony
- UserNotifications


## [1.1.1] - 2025-11-26

### Added
- Enhanced permission management with async/await support for iOS 13+
- New `requestPermissions()` async method for modern Swift concurrency
- Completion-based `requestPermissions(completion:)` for backward compatibility
- Public `currentIDFA()` method to safely retrieve IDFA with proper authorization checks
- Three listener protocols for better event handling:
  - `BeaconListener` - Beacon detection events
  - `SyncListener` - API synchronization status
  - `RegionListener` - Region entry/exit events
- Public methods to get beacon data:
  - `getActiveBeacons()` - Returns beacons seen within last 5 seconds
  - `getAllBeacons()` - Returns all detected beacons
- Region tracking with automatic state change detection

### Changed
- Improved IDFA handling with proper ATT authorization checks
- Better privacy compliance with iOS 14+ tracking authorization
- Refactored listener architecture with add/remove methods
- Enhanced background beacon monitoring
- Improved error handling and retry logic for API calls

### Fixed
- IDFA now returns empty string when tracking is not authorized
- Proper handling of App Tracking Transparency on iOS 14.5+
- Memory leaks with listener cleanup in deinit
- Region state change notifications

## [1.1.0]

### Added
- Initial stable release
- Basic beacon detection functionality
- API synchronization
- Background monitoring support

## [1.0.0]

### Added
- Initial release of BearoundSDK
- Core beacon scanning capabilities
- Basic API integration
