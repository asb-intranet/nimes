'use client';
import {useState,useEffect} from 'react';
import {supabase} from '@/lib/supabase';
export function usePlanningNotes(start:string,end:string){
 const [notes,setNotes]=useState<any[]>([]);const [error,setError]=useState('');
 useEffect(()=>{let active=true;async function load(){const r=await supabase.rpc('asb_notes_v136',{week_start:start,week_end:end});if(active){if(r.error){setError(r.error.message);setNotes([])}else{setNotes(r.data||[]);setError('')}}}void load();const timer=setInterval(load,15000);return()=>{active=false;clearInterval(timer)}},[start,end]);
 return {notes,error,setNotes};
}
export function NoteEditor({scope,id,value,address,onSaved}:{scope:string,id:string,value:string,address?:string,onSaved:(value:string)=>void}){
 const [editing,E]=useState(false),[draft,D]=useState(''),[busy,B]=useState(false);
 async function save(){B(true);try{const r=await supabase.rpc('asb_save_note_v136',{note_scope:scope,note_target:id,note_content:draft});if(r.error)throw r.error;onSaved(draft);E(false)}catch(e:any){alert(e.message||String(e))}finally{B(false)}}
 if(scope!=="project"&&!value.trim()&&!editing)return <button className="my-1 text-xs text-slate-500 underline" onClick={()=>{D("");E(true)}}>+ Ajouter une consigne</button>;
 return <div className="my-2 rounded-xl border border-amber-300 bg-amber-50 p-3 text-amber-950"><div className="flex items-center justify-between gap-2"><b>{scope==='project'?'📍 Note générale du chantier':'📝 Consignes de l’intervention'}</b><button className="rounded border border-amber-400 px-2 py-1 text-sm" onClick={()=>{D(value);E(true)}}>{value?'Modifier':'+ Ajouter'}</button></div>{address&&<p className="mt-1 text-sm">Adresse : {address}</p>}{editing?<div className="mt-2 space-y-2"><textarea className="w-full rounded border p-2 text-slate-900" rows={3} maxLength={8000} value={draft} onChange={e=>D(e.target.value)} placeholder="Digicode, accès, livraison, consignes…"/><button disabled={busy} onClick={save} className="rounded bg-slate-900 px-3 py-2 text-white">Enregistrer</button> <button disabled={busy} onClick={()=>E(false)}>Annuler</button></div>:value?<p className="mt-2 whitespace-pre-wrap text-sm">{value}</p>:<p className="text-xs">Aucune note renseignée.</p>}</div>
}
