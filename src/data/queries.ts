import { getCollection } from 'astro:content';
export const papers = async () => (await getCollection('papers', e => !e.data.draft)).sort((a,b)=> +b.data.date - +a.data.date);
export const projects = async () => (await getCollection('projects', e => !e.data.draft)).sort((a,b)=> a.data.order - b.data.order);
