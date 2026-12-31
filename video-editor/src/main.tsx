import { createRoot } from 'react-dom/client';
import { App } from './ui/App';
import { loadFonts } from './render/fonts';
import './ui/app.css';
void loadFonts();
createRoot(document.getElementById('root')!).render(<App />);
