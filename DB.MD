# Base de datos de D4G

La app guarda sus datos en SQLite, en el archivo privado `d4g.db` del telefono. El esquema vive en `lib/data/services/app_database.dart` y hoy esta en la version 5.

Este documento separa lo que ya existe de lo que esta propuesto y aun no se implementa.

## Esquema actual

### Gastos e ingresos

```
expenses        una compra
  id            entero, clave primaria
  category      texto: super, negocio, restorant, online
  place         texto o nulo: Rincon Pan, Lider
  date          texto yyyy-MM-dd
  receipt_file  texto o nulo, nombre de la copia privada
  receipt_name  texto o nulo, nombre original

expense_items   los items de una compra
  id            entero, clave primaria
  expense_id    entero, apunta a expenses.id
  name          texto: Pan
  cost          entero, pesos

places          opciones del segundo dropdown
  id            entero, clave primaria
  category      texto, igual que en expenses
  name          texto, unico por categoria sin distinguir mayusculas

incomes         ingresos
  id            entero, clave primaria
  amount        entero, pesos
  date          texto yyyy-MM-dd
  receipt_file  texto o nulo, nombre de la copia privada
  receipt_name  texto o nulo, nombre original
```

### Pagos del mes

```
bills           cuentas fijas: Arriendo, Luz, Youtube y las que se agreguen
  id            entero, clave primaria
  name          texto, unico
  since         texto yyyy-MM, primer mes en que se cobra
  active        0 o 1; una cuenta quitada queda en 0 y conserva sus pagos
  kind          texto: account (la paga el usuario) o subscription (se cobra sola)
  pay_url       texto o nulo, sitio https donde se paga
  client_number texto o nulo, numero de cliente en ese sitio
  uses_bank     0 o 1, se paga por transferencia
  method        texto o nulo: credit, debit
  charge_day    dia de cobro de una suscripcion; 31 pasa al ultimo dia en meses cortos

bill_payments   estado de una cuenta en un mes
  bill_id       entero, apunta a bills.id
  month         texto yyyy-MM, clave primaria junto con bill_id
  paid          0 o 1
  amount        entero o nulo, pesos
  paid_on       texto yyyy-MM-dd o nulo
  receipt_file  texto o nulo
  receipt_name  texto o nulo
```

### Recordatorios

```
reminders       avisos personales
  id            entero, clave primaria
  text          texto del aviso
  due           texto yyyy-MM-ddTHH:mm:ss, hora local del proximo aviso
  repeat        texto: none, daily, weekly, monthly
  day           dia elegido, para que un aviso mensual del 31 vuelva al 31 despues de febrero
  state         texto: pending, fired, done
  snoozed_until texto o nulo, mismo formato que due, cuando se pospone 10 minutos
```

### Tareas y notas

```
todos           tareas
  id            entero, clave primaria
  title         texto
  completed     0 o 1, hecha
  started       0 o 1, en curso; sin started ni completed esta por hacer
  priority      texto: high, normal, low
  project       texto o nulo: Casa
  reminded_at   milisegundos o nulo, ultima vez que se pregunto si sigue pendiente
  created_at    milisegundos
  updated_at    milisegundos

notes           notas e ideas
  id            entero, clave primaria
  text          texto; las etiquetas se escriben dentro: #ideas
  created_at    milisegundos
  updated_at    milisegundos
```

### Otras tablas

```
settings        key, value: tema, mes desde el que se controlan los pagos avisos de pagos (bill_alerts, bill_alerts_time, bill_alerts_last), resumen (summary: off, daily, weekly; stale_tasks, digest_time, digest_last) y prueba de avisos hecha (reminders_tested)
```

## Reglas

- El dinero se guarda como entero en pesos: `45000`, no `$45 000`. El formato es solo visual.
- Los dias se guardan como texto `yyyy-MM-dd`, para que un cambio de zona horaria no los mueva.
- El total de una compra y el saldo no se guardan, se calculan al leer. Un registro del pasado actualiza solo su mes y el saldo.
- Saldo = suma de `incomes.amount` - suma de `expense_items.cost` - suma de `bill_payments.amount` con `paid = 1`.
- El estado de un pago no se guarda, se calcula: una cuenta atrasa desde el dia 2 del mes siguiente y una suscripcion pide confirmar desde su dia de cobro.
- Las estadisticas salen de `bill_payments` con `paid = 1`. Un mes sin fila no es un cero.
- `expenses.place` guarda el nombre del lugar, no el id de `places`. SQLite no valida las relaciones: al borrar una compra, la app borra tambien sus items.
- Los comprobantes son copias en la carpeta privada `receipts/`. La base solo guarda sus nombres. Los PDF se copian intactos; las fotos se reducen a 1600 px y calidad 80, salvo que la original pese menos.
- `Reminders.kt` y `Digest.kt` leen y actualizan `reminders` y `todos`, y leen `bills`, `bill_payments`, `expenses`, `expense_items` y `settings`, para avisar con la app cerrada. Un cambio en esas tablas se hace en los dos lados.
- Todo cambio de esquema sube `databaseVersion` y agrega su paso en `_onUpgrade`, sin perder datos.

### Ejemplo

Una compra de $5 200 en Rincon Pan:

```
expenses:       id=1, category=negocio, place=Rincon Pan, date=2026-11-03
expense_items:  expense_id=1, name=Pan,   cost=1200
                expense_id=1, name=Queso, cost=2000
                expense_id=1, name=Jamon, cost=2000
```

## Registros del pasado

Hoy se ingresan uno a uno desde la app, con fechas desde 2020. No conviene editar `d4g.db` a mano: Android lo deja en una carpeta privada y un error puede danar los datos.

## Propuesto, sin implementar

### Importar y exportar CSV

Un boton Importar en Ajustes leeria una planilla con una fila por item, y Exportar generaria el mismo formato como respaldo. Los comprobantes no van en el CSV.

```
fecha,tipo,categoria,lugar,nombre,monto
2026-11-03,gasto,negocio,Rincon Pan,Pan,1200
2026-11-03,gasto,negocio,Rincon Pan,Queso,2000
2026-11-30,ingreso,,,Sueldo,1700689
2026-11-30,pago,,,Arriendo,450000
```

- `fecha`: `yyyy-MM-dd`.
- `tipo`: `gasto`, `ingreso` o `pago`.
- `categoria`: solo para gastos, con los valores de `expenses.category`.
- `lugar`: obligatorio en `super` y `negocio`, vacio en el resto. Si no existe, se crea.
- `nombre`: el item, la descripcion del ingreso o la cuenta fija.
- `monto`: entero positivo, sin signo ni separadores.

Las filas de gasto con la misma fecha, categoria y lugar formarian una sola compra. Antes de guardar se mostraria un resumen, y volver a importar el mismo archivo no deberia duplicar registros.

Falta resolver:

- `incomes` no tiene una columna para la descripcion, asi que "Sueldo" se perderia. Hay que agregarla.
- Un pago hecho el dia 1 suele corresponder al mes anterior. El CSV necesita una columna `mes` para no adivinarlo.
- Dos compras el mismo dia en el mismo lugar quedarian unidas. Si importa separarlas, hace falta un numero de compra.

### Saldo inicial

Cargar gastos antiguos sin los ingresos de esos meses bajaria el saldo. Se guardaria en `settings` un monto y una fecha de partida: los movimientos anteriores a esa fecha quedarian como historial, sin afectar el saldo.

### Autocompletar

Al escribir un item, la app sugeriria nombres ya usados en ese lugar con el ultimo precio pagado. No requiere cambiar tablas:

```sql
SELECT i.name, i.cost, MAX(e.date) AS last_date
FROM expense_items i
JOIN expenses e ON e.id = i.expense_id
WHERE e.place = 'Rincon Pan' AND i.name LIKE 'Pa%'
GROUP BY i.name COLLATE NOCASE
ORDER BY last_date DESC
LIMIT 5;
```
