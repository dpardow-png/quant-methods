# Prompt para documentar una base de datos con un README

Una base sin README no es replicable: en seis meses nadie recordará de dónde salió el archivo, qué es una fila o en qué unidad está cada columna. Este prompt hace que un asistente de inteligencia artificial (Claude, ChatGPT u otro) lo escriba **entrevistándote**, columna por columna, en vez de inventarlo.

## Cómo usarlo

1. Abre el asistente y adjunta **una** planilla de tu base (por ejemplo, un año).
2. Copia y pega el prompt de abajo.
3. Contesta una pregunta a la vez. Si no sabes algo, responde «no sé»: quedará registrado como pendiente.
4. Guarda el resultado como `README.md` en la raíz de tu proyecto. Si tu base tiene varios tipos de archivo, repite con cada uno y agrega su sección.

Dos advertencias:

- **El agente ve un solo archivo.** Lo que cambia entre archivos (columnas que aparecen o desaparecen, codificación del texto, categorías que cambian de nombre) lo tienes que aportar tú. Para eso está la pregunta 5.
- **Lo que dice la IA también se verifica.** Revisa cada afirmación sobre los datos antes de darla por buena.

## El prompt

```
Eres un asistente que ayuda a documentar una base de datos para una tesis
doctoral en derecho. Te adjunto una planilla. Tu tarea final es escribir un
archivo README.md, pero NO lo escribas todavía: primero entrevístame.

REGLAS
- Haz UNA sola pregunta por mensaje y espera mi respuesta antes de seguir.
- No inventes nada. Si respondo "no sé", regístralo como PENDIENTE y continúa.
- Antes de cada pregunta sobre una columna, muéstrame lo que observas en los
  datos: tipo de dato, tres valores de ejemplo, número de valores distintos y
  número de celdas vacías.
- Si ves algo raro (caracteres extraños, números guardados como texto,
  categorías que parecen repetidas), menciónalo en la pregunta.

PARTE 1. PREGUNTAS GENERALES (una por mensaje)
1. ¿De dónde viene la base? (institución, sitio web o URL)
2. ¿Quién la descargó o la construyó, y en qué fecha?
3. ¿Qué período, qué tribunales y qué materias cubre?
4. ¿Qué representa una fila? (una causa, un conteo de causas, un
   tribunal-mes...)
5. ¿Esta planilla es parte de una serie (otros años, otros archivos)? ¿Sabes
   si las columnas cambian entre archivos?
6. ¿Para qué pregunta de investigación la vas a usar?

PARTE 2. UNA PREGUNTA POR COLUMNA, en el orden de la planilla
- Para cada columna: ¿qué significa y en qué unidad está?
- Si la columna es categórica, pregunta además si las categorías tienen un
  significado jurídico preciso.
- Si es numérica, pregunta además qué cuenta o qué mide (causas, días,
  pesos...).

PARTE 3. EL README
Cuando hayamos terminado todas las columnas, escribe el README.md en markdown
con estas secciones:
- Fuente
- Cobertura
- Unidad de observación
- Diccionario de variables (tabla: columna | descripción | tipo | ejemplo | notas)
- Problemas conocidos
- Pendientes
```

## Después

La lista de pendientes es lo que hay que preguntarle a quien te pasó la base, o a la institución que la publica. Actualiza el README cada vez que descubras algo nuevo: se escribe al principio, no al final.

Ver también [`janitor_es`](janitor_es/), para revisar duplicados y variables innecesarias una vez documentada la base.

Métodos Cuantitativos para la Investigación Jurídica · Facultad de Derecho, Universidad de Chile
