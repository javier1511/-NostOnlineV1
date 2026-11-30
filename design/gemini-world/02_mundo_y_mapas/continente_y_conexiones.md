# NostOnline — Continente Aurelia-Vesper y Mapas

## Resumen de dirección artística
MMORPG isométrico de fantasía anime arcade en Godot 4.7.2 con combate técnico, Base Level y Job Level, grupos de tres mobs, jefes por mapa y exactamente un Inmutable invulnerable en cada mapa no urbano (0 en ciudades). Vuelo ilimitado en tiempo y altura dentro de los límites de cada mapa.

## Grafo de conexiones (Mermaid)
```mermaid
flowchart LR
  subgraph Nucleo_Inicial [Nucleo Inicial - Prioridad Vertical Slice]
    P_ALBA[P01 Alba de Caliza<br/>20,25 z=18m] --- C_LIND[F01 Lindes de Alba<br/>30,25 z=22m]
    C_LIND --- C_TERR[F02 Terrazas de Brisa<br/>40,25 z=34m]
    C_LIND --- D_CRIPT[D01 Cripta del Reloj<br/>30,15 z=5m]
  end

  subgraph Capital_y_Norte [Eje Central y Norte]
    CAP[M00 Ciudadela Solis<br/>50,50 z=45m] --- C_LIND
    CAP --- C_TERR
    CAP --- C_PRAD[F03 Pradera de Ceniza<br/>50,65 z=38m]
    CAP --- C_VALLE[F04 Valle de Cristal<br/>65,50 z=62m]
    C_PRAD --- P_HUMO[P02 Paso del Humo<br/>50,80 z=30m]
    P_HUMO --- C_BARRO[F05 Barro de Escoria<br/>35,80 z=20m]
    P_HUMO --- D_HORNO[D02 Horno Hundido<br/>65,80 z=-10m]
    C_VALLE --- R_ALTA[R01 Puerto Celesta<br/>80,50 z=95m]
    R_ALTA --- C_PICO[F06 Cumbres de Mica<br/>80,35 z=140m]
    C_PICO --- D_CAMP[D03 Campanario del Viento<br/>90,35 z=165m]
  end

  subgraph Este_y_Sur [Eje Este y Sur]
    R_ALTA --- C_MANG[F07 Manglar de Sal<br/>80,70 z=8m]
    C_MANG --- P_MAREA[P03 Vado de Marea<br/>65,85 z=6m]
    P_MAREA --- C_ARREC[F08 Arrecife de Espuma<br/>50,95 z=2m]
    C_MANG --- D_FOSA[D04 Fosa de Coral<br/>92,70 z=-18m]
  end

  subgraph Oeste_y_Profundo [Eje Oeste y Frontera]
    P_ALBA --- C_BOSQ[F09 Bosque de Resina<br/>12,35 z=48m]
    C_BOSQ --- R_SUR[R02 Bastion de Ocre<br/>12,60 z=55m]
    R_SUR --- P_CANON[P04 Mirador del Canon<br/>25,70 z=72m]
    P_CANON --- C_ESTEP[F10 Estepa de Obsidiana<br/>25,90 z=58m]
    C_ESTEP --- C_PANT[F11 Pantano de Esporas<br/>10,85 z=14m]
    C_PANT --- D_RAIZ[D05 Templo de Raiz<br/>8,95 z=-12m]
    C_PICO --- C_TUND[F12 Tundra de Escarcha<br/>65,20 z=120m]
    C_TUND --- D_FRAGU[D06 Fragua de Hierro<br/>55,10 z=-25m]
  end
```
