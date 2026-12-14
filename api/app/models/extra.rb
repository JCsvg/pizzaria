class Extra
  MENU = [
    { id: 'requeijao', name: 'Borda de requeijão', price: 800, group: 'crust' },
    { id: 'cheddar', name: 'Borda de cheddar', price: 900, group: 'crust' },
    { id: 'mucarela', name: 'Muçarela extra', price: 550, group: 'topping' },
    { id: 'bacon', name: 'Bacon crocante', price: 650, group: 'topping' },
    { id: 'azeitona', name: 'Azeitonas', price: 300, group: 'topping' },
    { id: 'cebola', name: 'Cebola roxa', price: 250, group: 'topping' }
  ].freeze

  def self.select_for(ids)
    raise ArgumentError unless ids.is_a?(Array)

    # O cliente manda somente identificadores. Recuse duplicatas e opções desconhecidas.
    selected = MENU.select { |option| ids.include?(option[:id]) }
    raise ArgumentError unless selected.size == ids.size
    raise ArgumentError if selected.count { |option| option[:group] == 'crust' } > 1

    selected
  end
end
