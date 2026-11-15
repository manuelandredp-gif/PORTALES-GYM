import {eligibleRoutineCatalog,validateRoutine} from './routine_validation.ts';
import type {RoutineExercise} from './routine_validation.ts';
// Corre en Deno y en Node (el CI usa Node).
const test: (name: string, fn: () => void) => void = (globalThis as any).Deno?.test ?? (await import('node:test')).test;
const valid={days:[{name:'Día 1',exercise_ids:['a','b'],sets:3,reps:10,rest_seconds:90}]};
test('acepta exclusivamente ejercicios del catálogo',()=>{
 if(validateRoutine(valid,new Set(['a','b']),1).length!==1)throw new Error('No acepta válido');
});
test('solo peso corporal o máquinas operativas confirmadas',()=>{
 const catalog=[
  {id:'body',zone:'pecho',equipment:'peso_corporal'},
  {id:'confirmed',zone:'espalda',equipment:'maquina'},
  {id:'provisional',zone:'piernas',equipment:'maquina'},
  {id:'dumbbell',zone:'brazos',equipment:'mancuernas'},
 ];
 if(eligibleRoutineCatalog(catalog,new Set(['confirmed'])).map(e=>e.id).join(',')!=='body,confirmed')throw new Error('Inventó equipo disponible');
});
test('frecuencia inválida no acepta salida vacía',()=>{
 for(const days of [0,8,2.5,NaN]){
  let rejected=false;try{validateRoutine({days:[]},new Set(),days);}catch{rejected=true;}
  if(!rejected)throw new Error('Acepta frecuencia inválida');
 }
});
test('rechaza cobertura insuficiente, activación como fuerza y exceso diario',()=>{
 const catalog=new Map<string,RoutineExercise>([
  ['a',{id:'a',zone:'pecho',equipment:'peso_corporal'}],
  ['b',{id:'b',zone:'espalda',equipment:'peso_corporal'}],
  ['c',{id:'c',zone:'piernas',equipment:'peso_corporal'}],
 ]);
 const row={...valid.days[0],exercise_ids:['a','b','c']};
 if(validateRoutine({days:[row,row]},new Set(catalog.keys()),2,catalog).length!==2)throw new Error('Rechaza cobertura válida');
 const bad=[{days:[row,{...row,exercise_ids:['a','b']}]},{days:[{...row,sets:6,exercise_ids:['a','b','c','d','e']},row]}];
 for(const value of bad){
  let rejected=false;try{validateRoutine(value,new Set(['a','b','c','d','e']),2,catalog);}catch{rejected=true;}
  if(!rejected)throw new Error('Aceptó un reparto inválido');
 }
 catalog.set('b',{id:'b',zone:'espalda',equipment:'peso_corporal',source_id:'base-scapula'});
 let rejected=false;try{validateRoutine({days:[row,row]},new Set(catalog.keys()),2,catalog);}catch{rejected=true;}
 if(!rejected)throw new Error('Movilidad contó como fuerza');
});
test('rechaza IDs de otro gimnasio, duplicados, exceso y números no finitos',()=>{
 for(const changed of [{exercise_ids:['a','foreign']},{exercise_ids:['a','a']},{sets:999},{reps:Infinity},{rest_seconds:-1}]){
   let rejected=false;try{validateRoutine({days:[{...valid.days[0],...changed}]},new Set(['a','b']),1);}catch{rejected=true;}
   if(!rejected)throw new Error('Aceptó una prescripción inválida');
 }
});
