# Raw Accel (fork yank-machado)

Fork do [Raw Accel oficial](https://github.com/RawAccelOfficial/rawaccel) com melhorias no driver e nas ferramentas.

## O que muda neste fork

- **Configurações ativas desde o boot.** O driver salva a última configuração aplicada em `HKLM\SYSTEM\CurrentControlSet\Services\rawaccel\Parameters` e a restaura ao iniciar o Windows, já na tela de login. Não é preciso abrir a GUI nem rodar o `writer.exe` na inicialização. O reset da GUI apaga a cópia salva.
- **Validação no kernel.** O driver rejeita configurações com NaN, infinito ou valores fora do permitido, em vez de confiar no programa que enviou.
- **Sem condição de corrida.** Cada dispositivo tem dois buffers de estado, trocados sob spin lock. Um pacote do mouse nunca vê uma configuração aplicada pela metade.
- **Perfil identidade sem custo.** Se o perfil não altera o movimento, o driver pula toda a conta por pacote.
- **GUI:** erros de configuração de dispositivo voltaram a ser mostrados (antes eram trocados pelos erros de perfil).
- **writer.exe:** opção `--quiet` (grava erros em `writer.log` em vez de abrir janela) e procura o `settings.json` também na pasta do executável.

## Build

O workflow [`Build test package`](.github/workflows/build-test.yml) compila tudo a cada push e publica o artefato **RawAccel-test-x64**, com o driver assinado com um certificado de teste. Para compilar localmente (Visual Studio 2022 + WDK):

```powershell
powershell -ExecutionPolicy Bypass -File tools\build-test.ps1
```

## Testar o build

O driver deste fork **não tem a assinatura da Microsoft**, então só carrega com o modo de teste do Windows ligado. Isso exige o Secure Boot desligado, e anti-cheats como Vanguard e FACEIT não funcionam nesse modo.

1. Extraia o artefato e rode `1-preparar-e-instalar.ps1` como administrador. Reinicie.
2. Configure na GUI (`rawaccel.exe`) e clique em Apply.
3. Reinicie e rode `2-verificar.ps1` sem abrir a GUI: "Configurações ativas no driver" em verde confirma a restauração no boot.
4. Para voltar ao normal: `3-reverter.ps1` como administrador e reinicie.

## Com Secure Boot ligado (driver oficial)

O driver deste fork só carrega no modo de teste. Para ter as configurações ativas desde o boot **com Secure Boot, Vanguard e FACEIT**, use o Raw Accel oficial e rode, como administrador, na pasta dele:

```powershell
powershell -ExecutionPolicy Bypass -File .\rawaccel-autostart.ps1
```

O script cria uma tarefa agendada que roda como SYSTEM na inicialização do Windows e aplica o `settings.json` antes do login, com novas tentativas caso o driver ainda não esteja pronto. Use `-Modo Logon` para aplicar só no logon (sem administrador) e `-Remove` para desfazer.

**Antes de ligar o Secure Boot, desinstale o driver de teste com `3-reverter.ps1`.** Um filtro de mouse que não carrega pode deixar o Windows sem mouse.

---

# Raw Accel

Raw Accel is a Windows 10 & Windows 11 x86-64 driver which allows for the acceleration of mouse input in the raw input stream. It started as a replacement for [InterAccel](https://github.com/KovaaK/InterAccel) and has been extended with more acceleration types, charts, and other features.

## Anti-Cheat Friendly

[Releases](https://github.com/a1xd/rawaccel/releases/latest) of the Raw Accel driver are signed and run in system space. Raw Accel only modifies mouse input by a constant set of formulas, and adds a one-second delay when changing settings in order to mitigate its abuse.

## Getting Help

For an overview of everything Raw Accel has to offer, please see the [guide](doc/Guide.md). For questions, see the [FAQ](doc/FAQ.md) first.

## Development

Development of Raw Accel is ongoing. See "User Interface 2.0" below for work on next release. Bug reports and pull requests are always welcome.  Join [our Discord server](https://discord.gg/7pQh8zH) if you want to stay updated with releases or say hello.

### User Interface 2.0
The next release of Raw Accel is planned to have a new User Interface. Work for this is ongoing at https://github.com/RawAccelOfficial/rawaccel/tree/userinterface. Check out the ReadMe in that branch if interested in contributing.

## External Websites
Raw Accel has moved from its old home at https://github.com/a1xd/rawaccel to https://github.com/RawAccelOfficial/rawaccel. (If you are unsure, you can check that the original link redirects to the new one.)  
The latest version of Raw Accel is always hosted [here on github](https://github.com/RawAccelOfficial/rawaccel). There is no other site or mirror where you can be sure get official versions of Raw Accel.   
Raw Accel is not affiliated with any external websites, such as rawaccel.net or rawaccel.com. If Raw Accel ever were to be affiliated with an external site, it would be mentioned here on github first.

## Credits
simon - Driver & Acceleration Logic  
\_m00se\_ - GUI, Gain features, Acceleration types  
Sidiouth  - Primary tester and sounding board  
TauntyArmordillo - Originator of the ideas behind Synchronous and Natural curve types
Kovaak - Brought us together
