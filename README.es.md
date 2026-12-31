# Tinta para macOS

[English](README.md) · [Licencia MIT](LICENSE)

Tinta aplica un efecto de papel a toda la pantalla del Mac. Puedes elegir un tono cálido, suavizar los blancos y dar a la imagen una textura fina. Pulsa **Control + Opción + Comando + Esc** desde cualquier app para volver a los colores originales.

[![Tinta muestra los tonos Papel, Ocaso, Ámbar, Brasa y Rojo y activa la escala de grises sobre un paisaje de montaña](docs/tinta.webp)](docs/tinta.mp4?raw=true)

[▶ Ver la demo de 12 segundos](docs/tinta.mp4?raw=true) · MP4 · 1600 × 1000

## Compilar y abrir

Necesitas macOS 14 o posterior y la versión completa de Xcode. La app usa los frameworks de Apple y firma local ad hoc. No necesitas cuenta de desarrollador ni dependencias externas.

Abre `Tinta.xcodeproj`, elige **Tinta → My Mac** y pulsa **⌘R**. También puedes ejecutar estos comandos desde la carpeta del proyecto.

```sh
./build.sh
open build/Build/Products/Release/Tinta.app
```

Para usar Tinta a diario, cierra la copia de desarrollo y arrastra la app compilada a Aplicaciones. Evita ejecutar dos copias a la vez.

## Ajustar la pantalla

Elige una muestra debajo de **Textura** o abre **Material** desde el sol de la barra de menús. **Algodón** tiene fibras suaves, **Lino** una trama tejida, **Arroz** una trama de pequeños cuadrados en relieve, **Libro** una pulpa más gruesa y **Acuarela** un relieve irregular. Las muestras amplían las tramas reales para que puedas compararlas.

Prueba **Lectura** para leer en escala de grises cálida o **Trabajo** para conservar el color. La primera vez que eliges un perfil se guarda tu configuración anterior. Para recuperarla, elige **Perfiles → Volver a mis ajustes**.

| Control | Efecto |
| --- | --- |
| Papel, Ocaso, Ámbar, Brasa y Rojo | Elige un tono. Tinta recuerda la calidez de cada uno por separado. |
| Brillo | Atenúa la imagen por software y conserva el brillo físico del monitor. |
| Calidez | Gradúa el tono seleccionado desde la pantalla principal. Rojo empieza al 79 %. |
| Mate | Reduce los blancos más intensos y suaviza las sombras. |
| Textura | Ajusta la intensidad del material. A cero desaparece el grano. Si eliges una muestra cuando está a cero, sube al 50 %. |
| Horario | Define horas y tonos para el día, la tarde y la noche. Elegir un tono manualmente pausa el horario. |

Al cerrar la ventana el filtro sigue activo. El sol de la barra de menús permite volver a abrirla o salir. Al salir se restauran las curvas de color guardadas. En Ajustes puedes elegir inglés, español o el idioma del sistema.

## Privacidad y compatibilidad

Tinta guarda las preferencias en el Mac. No incluye telemetría, servidores, captura de pantalla ni solicitudes de red. El atajo global usa el mecanismo de atajos de macOS.

La app usa las tablas de color de Core Graphics y una capa transparente de Core Animation que deja pasar los clics. Si una pantalla rechaza los cambios de color, usa una superposición aproximada. La escala de grises depende de funciones privadas de UniversalAccess que Apple podría cambiar. Si el interruptor no funciona, revisa **Ajustes del Sistema → Accesibilidad → Pantalla → Filtros de color**. El efecto es visual. No altera el revestimiento ni el parpadeo del monitor.

## Desarrollo

Ejecuta `./test-mac.sh` para comprobar los horarios, perfiles, ajustes guardados, texturas, curvas de color y traducciones. Añade `--benchmark` para comparar el tiempo de CPU que lleva dibujar la textura y actualizar las propiedades de la capa. La prueba excluye la composición final de la GPU.

Los cinco tonos de referencia proceden de la [demo web de Phos](https://phosapp.co/). Tinta es una implementación independiente. La ilustración del lago se generó para este proyecto con la herramienta de imágenes de OpenAI.
