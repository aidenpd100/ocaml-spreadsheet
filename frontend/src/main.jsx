import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './global.css'
import { make as App } from './App.res.js'

createRoot(document.getElementById('root')).render(
  <StrictMode>
    <App />
  </StrictMode>,
)
