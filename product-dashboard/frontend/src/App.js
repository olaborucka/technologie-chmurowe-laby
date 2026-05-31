import React, { useState, useEffect } from 'react';
import { BrowserRouter, Routes, Route, Link } from 'react-router-dom';

const Home = () => <h1>Strona Główna</h1>;

const Products = () => {
  const [items, setItems] = useState([]);
  const [name, setName] = useState('');

  const fetchItems = () => fetch('/api/items').then(res => res.json()).then(setItems);
  useEffect(() => { fetchItems(); }, []);

  const addProduct = (e) => {
    e.preventDefault();
    fetch('/api/items', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name })
    }).then(() => { setName(''); fetchItems(); });
  };

  return (
    <div>
      <h1>Produkty</h1>
      <form onSubmit={addProduct}>
        <input value={name} onChange={e => setName(e.target.value)} placeholder="Nowy produkt" />
        <button type="submit">Dodaj</button>
      </form>
      <ul>{items.map(i => <li key={i.id}>{i.name}</li>)}</ul>
    </div>
  );
};

const Stats = () => {
  const [stats, setStats] = useState(null);
  useEffect(() => { fetch('/api/stats').then(res => res.json()).then(setStats); }, []);
  return (
    <div>
      <h1>Statystyki</h1>
      {stats && <p>Produkty: {stats.productCount} | Host: {stats.instanceId}</p>}
    </div>
  );
};

export default function App() {
  return (
    <BrowserRouter>
      <nav><Link to="/">Home</Link> | <Link to="/products">Produkty</Link> | <Link to="/stats">Statystyki</Link></nav>
      <Routes>
        <Route path="/" element={<Home />} />
        <Route path="/products" element={<Products />} />
        <Route path="/stats" element={<Stats />} />
      </Routes>
    </BrowserRouter>
  );
}