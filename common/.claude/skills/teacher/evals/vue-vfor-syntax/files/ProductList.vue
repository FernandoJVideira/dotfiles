<script setup>
const products = [
  { id: 1, name: 'Keyboard', price: 49.9 },
  { id: 2, name: 'Mouse', price: 19.5 },
]
</script>

<template>
  <ul>
    <li v-for="product of in products">{{ product.name }} - {{ product.price }}</li>
  </ul>
</template>
